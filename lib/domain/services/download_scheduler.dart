/// Asks the platform to run the download queue outside the current UI.
abstract interface class DownloadScheduler {
  Future<void> requestRun();
}

/// Used on platforms without a background task runner.
class NoopDownloadScheduler implements DownloadScheduler {
  const NoopDownloadScheduler();

  @override
  Future<void> requestRun() async {}
}
