/// Preferences that shape the download queue.
class DownloadPreferences {
  const DownloadPreferences({
    this.wifiOnly = true,
    this.autoDeleteFinished = false,
  });

  /// Wait for Wi-Fi or Ethernet instead of using mobile data.
  final bool wifiOnly;

  /// Remove files once the user finishes the chapter or episode.
  final bool autoDeleteFinished;

  DownloadPreferences copyWith({bool? wifiOnly, bool? autoDeleteFinished}) {
    return DownloadPreferences(
      wifiOnly: wifiOnly ?? this.wifiOnly,
      autoDeleteFinished: autoDeleteFinished ?? this.autoDeleteFinished,
    );
  }
}
