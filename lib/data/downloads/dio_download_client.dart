import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../domain/services/download_client.dart';

/// Dio-backed byte transfer for the download queue.
class DioDownloadClient implements DownloadClient {
  DioDownloadClient({
    Dio? dio,
    String userAgent = defaultUserAgent,
    this.maxTextBytes = defaultMaxTextBytes,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 20),
               receiveTimeout: const Duration(seconds: 30),
               headers: {'User-Agent': userAgent},
             ),
           ),
       _userAgent = userAgent;

  static const defaultUserAgent =
      'AnimediaBrah/1.1.2 (downloader; respects site terms)';
  static const defaultMaxTextBytes = 2 * 1024 * 1024;

  final Dio _dio;
  final String _userAgent;
  final int maxTextBytes;

  @override
  Future<void> download(
    Uri url,
    String destination, {
    DownloadProgressCallback? onProgress,
    DownloadCancelToken? cancelToken,
  }) async {
    cancelToken?.throwIfCancelled();
    if (!_isWebUri(url)) {
      throw const DownloadClientException(
        "That link isn't a web address this app can download.",
      );
    }
    final dioCancel = CancelToken();
    final file = File(destination);
    await file.parent.create(recursive: true);

    try {
      final response = await _dio.download(
        url.toString(),
        destination,
        cancelToken: dioCancel,
        deleteOnError: true,
        options: Options(headers: {'User-Agent': _userAgent}),
        onReceiveProgress: (received, total) {
          if (cancelToken?.isCancelled ?? false) {
            if (!dioCancel.isCancelled) {
              dioCancel.cancel();
            }
            return;
          }
          onProgress?.call(received, total > 0 ? total : null);
        },
      );
      cancelToken?.throwIfCancelled();
      if (!_isWebUri(response.realUri)) {
        await file.delete().catchError((_) => file);
        throw const DownloadClientException(
          "That link redirected somewhere this app can't download.",
        );
      }
    } on DioException catch (error) {
      if (cancelToken?.isCancelled ?? false) {
        throw const DownloadCancelledException();
      }
      if (CancelToken.isCancel(error)) {
        throw const DownloadCancelledException();
      }
      throw DownloadClientException(_messageFor(error));
    } on FileSystemException {
      throw const DownloadClientException(
        "Couldn't write this file. Check your storage space and try again.",
      );
    }
  }

  @override
  Future<String> fetchText(Uri url, {DownloadCancelToken? cancelToken}) async {
    cancelToken?.throwIfCancelled();
    if (!_isWebUri(url)) {
      throw const DownloadClientException(
        "That link isn't a web address this app can download.",
      );
    }
    final dioCancel = CancelToken();
    var readComplete = false;
    try {
      final response = await _dio.getUri<ResponseBody>(
        url,
        cancelToken: dioCancel,
        options: Options(
          responseType: ResponseType.stream,
          receiveDataWhenStatusError: false,
          headers: {'User-Agent': _userAgent},
        ),
      );
      cancelToken?.throwIfCancelled();
      if (!_isWebUri(response.realUri)) {
        throw const DownloadClientException(
          "That link redirected somewhere this app can't download.",
        );
      }
      final declaredLength = int.tryParse(
        response.headers.value(Headers.contentLengthHeader) ?? '',
      );
      if (declaredLength != null && declaredLength > maxTextBytes) {
        throw const DownloadClientException(
          'The playlist is too large to read.',
        );
      }
      final body = response.data;
      final builder = BytesBuilder(copy: false);
      if (body != null) {
        await for (final chunk in body.stream) {
          cancelToken?.throwIfCancelled();
          if (builder.length + chunk.length > maxTextBytes) {
            throw const DownloadClientException(
              'The playlist is too large to read.',
            );
          }
          builder.add(chunk);
        }
      }
      cancelToken?.throwIfCancelled();
      readComplete = true;
      return utf8.decode(builder.takeBytes(), allowMalformed: true);
    } on DioException catch (error) {
      if (cancelToken?.isCancelled ?? false || CancelToken.isCancel(error)) {
        throw const DownloadCancelledException();
      }
      throw DownloadClientException(_messageFor(error));
    } finally {
      if (!readComplete) dioCancel.cancel();
    }
  }

  bool _isWebUri(Uri uri) =>
      (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty;

  String _messageFor(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.sendTimeout:
        return 'The server took too long to respond. Try again in a moment.';
      case DioExceptionType.connectionError:
        return "Couldn't reach the server. Check your connection and try again.";
      case DioExceptionType.badResponse:
        final status = error.response?.statusCode;
        if (status == 429 || status == 503) {
          return 'The site asked us to slow down. Try again in a little while.';
        }
        return status == null
            ? "The server didn't accept this download."
            : 'The server returned $status for this download.';
      case DioExceptionType.cancel:
        throw const DownloadCancelledException();
      case DioExceptionType.badCertificate:
        return "This server's certificate couldn't be verified.";
      case DioExceptionType.unknown:
        return "Couldn't download this chapter. Check your connection and try again.";
    }
  }
}
