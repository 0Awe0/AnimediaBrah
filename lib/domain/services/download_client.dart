/// Cooperative cancellation shared by downloads and their callers.
class DownloadCancelToken {
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() => _cancelled = true;

  void throwIfCancelled() {
    if (_cancelled) {
      throw const DownloadCancelledException();
    }
  }
}

class DownloadCancelledException implements Exception {
  const DownloadCancelledException();
}

/// Reports received bytes and the total when the server sends one.
typedef DownloadProgressCallback = void Function(int received, int? total);

/// Byte transfer used by the download queue. Kept as an interface so the queue
/// can be tested without a network.
abstract interface class DownloadClient {
  Future<void> download(
    Uri url,
    String destination, {
    DownloadProgressCallback? onProgress,
    DownloadCancelToken? cancelToken,
  });

  Future<String> fetchText(Uri url, {DownloadCancelToken? cancelToken});
}

/// A transfer failure with a friendly message.
class DownloadClientException implements Exception {
  const DownloadClientException(this.message);

  final String message;

  @override
  String toString() => message;
}
