import 'dart:io';

import 'package:dio/dio.dart';

import '../../domain/services/download_client.dart';

/// Dio-backed byte transfer for the download queue.
class DioDownloadClient implements DownloadClient {
  DioDownloadClient({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 20),
              headers: const {
                'User-Agent':
                    'Mozilla/5.0 (compatible; AnimediaBrah downloader)',
              },
            ),
          );

  final Dio _dio;

  @override
  Future<void> download(
    Uri url,
    String destination, {
    DownloadProgressCallback? onProgress,
    DownloadCancelToken? cancelToken,
  }) async {
    cancelToken?.throwIfCancelled();
    final dioCancel = CancelToken();
    final file = File(destination);
    await file.parent.create(recursive: true);

    try {
      await _dio.download(
        url.toString(),
        destination,
        cancelToken: dioCancel,
        deleteOnError: true,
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
    final dioCancel = CancelToken();
    try {
      final response = await _dio.get<String>(
        url.toString(),
        cancelToken: dioCancel,
        options: Options(responseType: ResponseType.plain),
      );
      cancelToken?.throwIfCancelled();
      return response.data ?? '';
    } on DioException catch (error) {
      if (cancelToken?.isCancelled ?? false || CancelToken.isCancel(error)) {
        throw const DownloadCancelledException();
      }
      throw DownloadClientException(_messageFor(error));
    }
  }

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
