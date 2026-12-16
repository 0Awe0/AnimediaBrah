import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:animediabrah/data/downloads/dio_download_client.dart';
import 'package:animediabrah/domain/services/download_client.dart';
import 'package:animediabrah_extractors/animediabrah_extractors.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.respond);

  final Future<ResponseBody> Function(RequestOptions options) respond;
  RequestOptions? last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    last = options;
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

Dio _dioWith(_FakeAdapter adapter) {
  return Dio()..httpClientAdapter = adapter;
}

void main() {
  group('DioExtractorHttpClient', () {
    test('sends a transparent user agent and reads HTML', () async {
      final adapter = _FakeAdapter(
        (_) async => ResponseBody.fromString(
          '<html>ok</html>',
          200,
          headers: {
            Headers.contentTypeHeader: ['text/html; charset=utf-8'],
          },
        ),
      );
      final client = DioExtractorHttpClient(
        dio: _dioWith(adapter),
        userAgent: 'TestAgent/1.0',
      );

      final response = await client.get(Uri.parse('https://example.com/a'));

      expect(response.body, '<html>ok</html>');
      expect(response.contentType, contains('text/html'));
      expect(adapter.last!.headers['User-Agent'], 'TestAgent/1.0');
    });

    test('refuses pages larger than the cap', () async {
      final adapter = _FakeAdapter(
        (_) async => ResponseBody.fromString('x' * 20, 200),
      );
      final client = DioExtractorHttpClient(
        dio: _dioWith(adapter),
        maxResponseBytes: 10,
      );

      await expectLater(
        client.get(Uri.parse('https://example.com/big')),
        throwsA(
          isA<ExtractorException>().having(
            (error) => error.message,
            'message',
            contains('too large'),
          ),
        ),
      );
    });

    test('cancels the transport when headers exceed the cap', () async {
      final cancelled = Completer<void>();
      final transport = StreamController<Uint8List>(
        onCancel: cancelled.complete,
      );
      final adapter = _FakeAdapter(
        (_) async => ResponseBody(
          transport.stream,
          200,
          headers: {
            Headers.contentLengthHeader: ['20'],
          },
        ),
      );
      final client = DioExtractorHttpClient(
        dio: _dioWith(adapter),
        maxResponseBytes: 10,
      );

      await expectLater(
        client.get(Uri.parse('https://example.com/big')),
        throwsA(isA<ExtractorException>()),
      );
      await cancelled.future.timeout(const Duration(seconds: 2));
      await transport.close();
    });

    test('reports rate limits with Retry-After', () async {
      final adapter = _FakeAdapter(
        (_) async => ResponseBody.fromString(
          '',
          429,
          headers: {
            'retry-after': ['7'],
          },
        ),
      );
      final client = DioExtractorHttpClient(dio: _dioWith(adapter));

      await expectLater(
        client.get(Uri.parse('https://example.com/limited')),
        throwsA(
          isA<ExtractorException>()
              .having((error) => error.statusCode, 'statusCode', 429)
              .having((error) => error.isRateLimited, 'isRateLimited', isTrue)
              .having(
                (error) => error.retryAfter,
                'retryAfter',
                const Duration(seconds: 7),
              ),
        ),
      );
    });

    test('rejects non-web links before fetching', () async {
      final adapter = _FakeAdapter(
        (_) async => throw StateError('should not fetch'),
      );
      final client = DioExtractorHttpClient(dio: _dioWith(adapter));

      await expectLater(
        client.get(Uri.parse('file:///etc/passwd')),
        throwsA(isA<ExtractorException>()),
      );
      expect(adapter.last, isNull);
    });
  });

  group('DioDownloadClient', () {
    test('fetchText caps the response size', () async {
      final adapter = _FakeAdapter(
        (_) async => ResponseBody.fromString('123456', 200),
      );
      final client = DioDownloadClient(dio: _dioWith(adapter), maxTextBytes: 5);

      await expectLater(
        client.fetchText(Uri.parse('https://example.com/list.m3u8')),
        throwsA(
          isA<DownloadClientException>().having(
            (error) => error.message,
            'message',
            contains('too large'),
          ),
        ),
      );
    });

    test(
      'fetchText returns small text with a transparent user agent',
      () async {
        final adapter = _FakeAdapter(
          (_) async => ResponseBody.fromString('#EXTM3U\n', 200),
        );
        final client = DioDownloadClient(
          dio: _dioWith(adapter),
          userAgent: 'TestDownloader/1.0',
        );

        final text = await client.fetchText(
          Uri.parse('https://example.com/list.m3u8'),
        );

        expect(text, '#EXTM3U\n');
        expect(adapter.last!.headers['User-Agent'], 'TestDownloader/1.0');
      },
    );

    test('download validates links and writes files', () async {
      final directory = await Directory.systemTemp.createTemp(
        'animediabrah-download-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final adapter = _FakeAdapter(
        (_) async => ResponseBody.fromString('episode-bytes', 200),
      );
      final client = DioDownloadClient(
        dio: _dioWith(adapter),
        userAgent: 'TestDownloader/1.0',
      );

      await expectLater(
        client.download(
          Uri.parse('file:///etc/passwd'),
          p.join(directory.path, 'bad.bin'),
        ),
        throwsA(isA<DownloadClientException>()),
      );
      expect(adapter.last, isNull);

      final path = p.join(directory.path, 'episode.mp4');
      await client.download(Uri.parse('https://example.com/episode.mp4'), path);
      expect(await File(path).readAsString(), 'episode-bytes');
      expect(adapter.last!.headers['User-Agent'], 'TestDownloader/1.0');
    });
  });
}
