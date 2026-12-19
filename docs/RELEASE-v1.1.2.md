# AnimediaBrah v1.1.2

## What's new

- **Watch in app:** Paste an episode link or open a saved episode. When a site
  needs its own web player, AnimediaBrah shows the uncropped video and playback
  controls inside the app. Brave opens only when you choose **Open in Brave**.
- **Player settings:** On supported players, use the gear to change quality,
  subtitles, playback speed, or audio. The available options depend on the episode.
- **Fullscreen:** Expand the player on Windows or switch to landscape on Android
  phones. Press Escape or Back to return without restarting the episode.
- **Smoother manga scrolling:** The reader reserves space for loading pages and
  keeps your place when images above you change size. Scrolling up with a mouse
  wheel no longer zooms the page.
- **Chapter and episode lists:** Read rows now have continuous shading that
  makes it easier to see where you left off.

## Install or update

- **Android:** Open `AnimediaBrah-v1.1.2-android.apk`. If you have the previous
  release signed with the same key, install it as an update.
- **Windows x64:** Extract `AnimediaBrah-v1.1.2-windows-x64.zip` into a new
  folder and run `animediabrah.exe`. Keep the DLLs and `data` folder together.
  Website playback requires the [Microsoft Edge WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/).
  If needed, install the [Visual C++ x64 Redistributable](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist).

AnimediaBrah doesn't include a catalog. Website playback depends on the source
and doesn't save watch progress in the app. Link imports still read public HTML
without running scripts.

Use `SHA256SUMS.txt` to verify downloads. The app is MIT-licensed. Third-party
licenses and playback build information are in `AnimediaBrah-v1.1.2-license-notices.zip`.
