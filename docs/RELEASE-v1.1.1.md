# AnimediaBrah v1.1.1

The first public open-source release of AnimediaBrah, a manga and novel reader
and anime player for Android and Windows. Bring your own links, organize your
library, and save supported chapters and episodes for offline use.

## What's new

- **Link options:** Paste or share a link, then choose **Add this link to
  library** or **Open in Brave**. Import reads the page's HTML without running
  scripts, and Brave opens only when you ask.
- **Library updates:** Re-imports and update checks preserve saved chapters,
  reading progress, and chapter IDs. Update checks slow down when a site
  asks them to.
- **Downloads:** Pause the queue or resume paused downloads together. Storage
  totals include downloads hidden by the content filter. Offline readers only
  accept local media filenames from download manifests.
- **Local profiles:** Rename profiles without losing their library or PIN.
  The PIN locks access within the app; it does not encrypt local data or backups.
- **Security:** Updated the bundled playback engine to mpv 0.42.0 and
  FFmpeg 9.1. Imports and playlist downloads cancel rejected HTTP responses
  instead of leaving them running.

## Install

- **Android:** Download and open `AnimediaBrah-v1.1.1-android.apk`.
  Android may ask for permission to install it from the app that opened it.
- **Windows (x64):** Extract `AnimediaBrah-v1.1.1-windows-x64.zip` and run
  `animediabrah.exe`. Keep the DLLs and `data` folder alongside the EXE.
  If needed, install the
  [Microsoft Visual C++ x64 Redistributable](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist).

Install Brave separately to use **Open in Brave**. AnimediaBrah ships without a
catalog. Pages that require scripts to show their chapters may not import,
and the app does not bypass DRM, paywalls, or sign-ins.

Use `SHA256SUMS.txt` to verify your download.

App code is available under the MIT License. Third-party notices and license
texts are available with the release and in **Settings → Open-source licenses**.
