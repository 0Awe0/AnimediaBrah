import 'dart:convert';
import 'dart:io' show HttpDate;
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'exception.dart';

/// A fetched HTML page. [uri] is the final URL after redirects, used to resolve
/// relative links and images.
class ExtractorResponse {
  const ExtractorResponse({
    required this.uri,
    required this.body,
    this.contentType,
  });

  final Uri uri;
  final String body;
  final String? contentType;
}

/// Small seam so extractors can be tested without the network.
abstract interface class ExtractorHttpClient {
  Future<ExtractorResponse> get(Uri uri);
}

/// Dio-backed client with friendly timeouts, a transparent user agent, and a
/// size cap so a hostile or broken page cannot exhaust memory.
class DioExtractorHttpClient implements ExtractorHttpClient {
  DioExtractorHttpClient({
    Dio? dio,
    String userAgent = defaultUserAgent,
    this.maxResponseBytes = defaultMaxResponseBytes,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 15),
               receiveTimeout: const Duration(seconds: 20),
               followRedirects: true,
               maxRedirects: 5,
               responseType: ResponseType.stream,
               headers: {
                 'User-Agent': userAgent,
                 'Accept': 'text/html,application/xhtml+xml',
               },
             ),
           ),
       _userAgent = userAgent;

  static const defaultUserAgent =
      'AnimediaBrah/1.1.2 (link importer; respects site terms)';
  static const defaultMaxResponseBytes = 5 * 1024 * 1024;

  final Dio _dio;
  final String _userAgent;
  final int maxResponseBytes;

  @override
  Future<ExtractorResponse> get(Uri uri) async {
    if (!_isWebUri(uri)) {
      throw const ExtractorException(
        'Only http and https links are supported.',
      );
    }

    final cancellation = CancelToken();
    var readComplete = false;
    try {
      final response = await _dio.getUri<ResponseBody>(
        uri,
        cancelToken: cancellation,
        options: Options(
          responseType: ResponseType.stream,
          receiveDataWhenStatusError: false,
          headers: {
            'User-Agent': _userAgent,
            'Accept': 'text/html,application/xhtml+xml',
          },
        ),
      );
      final finalUri = response.realUri;
      if (!_isWebUri(finalUri)) {
        throw const ExtractorException(
          "That link redirected somewhere this app can't open.",
        );
      }

      final declaredLength = int.tryParse(
        response.headers.value(Headers.contentLengthHeader) ?? '',
      );
      if (declaredLength != null && declaredLength > maxResponseBytes) {
        throw const ExtractorException('That page is too large to open.');
      }

      final body = response.data;
      final builder = BytesBuilder(copy: false);
      if (body != null) {
        await for (final chunk in body.stream) {
          if (builder.length + chunk.length > maxResponseBytes) {
            throw const ExtractorException('That page is too large to open.');
          }
          builder.add(chunk);
        }
      }
      readComplete = true;

      return ExtractorResponse(
        uri: finalUri,
        body: utf8.decode(builder.takeBytes(), allowMalformed: true),
        contentType: response.headers.value(Headers.contentTypeHeader),
      );
    } on ExtractorException {
      rethrow;
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 429 || status == 503) {
        throw ExtractorException(
          'The site asked us to slow down. Try again in a little while.',
          cause: error,
          statusCode: status,
          retryAfter: _retryAfter(error.response?.headers),
        );
      }
      if (status == 404) {
        throw ExtractorException(
          "That page wasn't found. Check the link and try again.",
          cause: error,
          statusCode: status,
        );
      }
      throw ExtractorException(
        "Couldn't open that link. Check it and try again.",
        cause: error,
        statusCode: status,
      );
    } finally {
      // Dio starts listening to the transport before returning the response.
      // Cancel it if we reject headers or stop partway through the body.
      if (!readComplete) cancellation.cancel();
    }
  }

  bool _isWebUri(Uri uri) =>
      (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty;

  Duration? _retryAfter(Headers? headers) {
    final raw = headers?.value('retry-after')?.trim();
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final seconds = int.tryParse(raw);
    if (seconds != null) {
      final bounded = seconds.clamp(0, 24 * 60 * 60);
      return Duration(seconds: bounded);
    }
    try {
      final when = HttpDate.parse(raw);
      final delay = when.difference(DateTime.now().toUtc());
      if (delay.isNegative) {
        return Duration.zero;
      }
      return delay > const Duration(hours: 24)
          ? const Duration(hours: 24)
          : delay;
    } on Object {
      return null;
    }
  }
}
