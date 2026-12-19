<p align="center">
  <img src="assets/branding/icon_1024.png" width="128" height="128" alt="AnimediaBrah app logo">
</p>

# AnimediaBrah

A free, open-source manga and novel reader and anime player for **Android**
and **Windows**. Bring your own links, organize your library, and pick up where
you left off. AnimediaBrah works with compatible web pages and ships without a
built-in catalog.

## Screenshots

<table>
  <tr>
    <td align="center" valign="top">
      <img src="docs/screenshots/android-home.png" width="250" alt="AnimediaBrah home screen on Android"><br>
      <sub><b>Android</b> · Home</sub>
    </td>
    <td align="center" valign="top">
      <img src="docs/screenshots/windows-home.png" width="600" alt="AnimediaBrah home screen on Windows"><br>
      <sub><b>Windows</b> · Home</sub>
    </td>
  </tr>
  <tr>
    <td align="center" valign="top">
      <img src="docs/screenshots/android-library.png" width="250" alt="AnimediaBrah library screen on Android"><br>
      <sub><b>Android</b> · Library</sub>
    </td>
    <td align="center" valign="top">
      <img src="docs/screenshots/windows-library.png" width="600" alt="AnimediaBrah library screen on Windows"><br>
      <sub><b>Windows</b> · Library</sub>
    </td>
  </tr>
</table>

<sub>Screenshots use a sample library and placeholder cover photos.
AnimediaBrah does not bundle a catalog.</sub>

## Download

Public builds are planned for this repository’s **Releases** page:

- **Android:** Download the APK and open it to install. Android may ask you
  to allow installs from the app you used to open the file.
- **Windows:** Download and extract the entire ZIP, then run
  `animediabrah.exe` from the extracted folder.

Install Brave separately if you want to open source pages from the app.
The source code is available under the [MIT License](LICENSE), and
[build instructions](#build-from-source) are below.

## What you can do

- Read manga and novels, or play anime from compatible user-supplied links.
- Save supported chapters and episodes for offline use. Pause the download queue
  or resume paused downloads from the Downloads screen.
- Search saved titles, chapters, and source links, or send a query to a source
  you select if it offers a compatible search form.
- Organize watchlists and reading lists, revisit history, and track activity
  streaks. Link out to AniList, MyAnimeList, or MangaUpdates to update your
  list on the tracker site.
- Keep separate local profiles with optional PINs, and move your library with
  JSON files. A backup includes progress and bookmarks; downloaded media stays
  on the device.

## How to import a link

1. Paste a series, chapter, or episode link into AnimediaBrah, or use
   **Share → AnimediaBrah** on Android.
2. In **Link options**, tap **Add this link to library**. The app fetches the
   page as HTML without running scripts.
3. Review the preview, correct the content type or page mode if needed, then
   save it. To keep a local copy of supported media, download it separately.

**Open in Brave** is a separate choice. AnimediaBrah opens the page in Brave
only when you tap that button and leaves your default browser setting alone.

Some sites load their chapter lists with JavaScript, so a list visible in
Brave may be unavailable to the importer. A series needs readable chapter or
episode links to import as a list. Re-importing or checking for updates
preserves saved chapters and progress.

Paste a watch or episode link and choose **Watch in app**, or select a saved
episode. When the HTML has no direct stream, AnimediaBrah loads the page in
the background and shows the uncropped video. On supported players, tap the
video or move the pointer over it, then use the settings gear to change quality,
subtitles, playback speed, or audio. Options depend on the episode. Other
players use standard video controls. Use the app's fullscreen button to expand
the video. On Android phones, fullscreen turns the player to landscape.
Press Escape or Back to return. The website player
doesn't save an AnimediaBrah watch position. On Windows, it requires the
Microsoft Edge WebView2 Runtime.

See [Privacy](PRIVACY.md) for how local profiles, backups, and network requests
work. The app does not bypass DRM, paywalls, or sign-ins.

## Design

Soft kawaii meets dark cinematic: a deep plum-black base, glow-friendly cover
art, fully rounded shapes, pastel pink and lilac accents, and the AnimediaBrah
mascot — a smiling open book in a coral play-button hat.

All color, radius, spacing, and type tokens live in
`lib/core/theme/app_theme.dart`, so the look can be changed in one place.
Dark, light, and AMOLED variants share the same accent palette.

## Build from source

Requirements:

- Flutter 3.50 or newer (Dart 3.14+)
- Android SDK Platform 37, SDK build tools, and JDK 21 for Android builds
- Visual Studio 2022 with the "Desktop development with C++" workload for
  Windows builds

```powershell
flutter doctor -v
flutter pub get
flutter devices
flutter run -d windows   # Or use an Android device ID from flutter devices.
```

### Windows without Developer Mode

Flutter asks Windows for directory symlinks when a plugin has a Windows
implementation. If Developer Mode is off and the terminal is not elevated,
`flutter pub get` stops with "Building with plugins requires symlink support."
The app does not need that setting: `tool/windows_plugin_links.ps1` creates
equivalent directory junctions instead.

Run it whenever `flutter pub get` adds or updates a Windows plugin:

```powershell
powershell -ExecutionPolicy Bypass -File tool\windows_plugin_links.ps1
```

The `pub get` that changes the plugin list may still end with the symlink
message; the metadata is written first, so run the script and carry on.

The script only touches `windows/flutter/ephemeral/.plugin_symlinks`; Flutter
accepts the junctions on the next build.

Quality gates used before every commit:

```sh
flutter analyze
flutter test
```

## Android builds (APK)

Install Android SDK Platform 37 and the Android SDK command-line tools in
Android Studio, then run `flutter doctor --android-licenses` and address the
Android toolchain checks in `flutter doctor -v`. Use JDK 21 to run Gradle:
current Android Lint uses Java 21 APIs during release builds. If Flutter picks
an older Android Studio JDK, point it at your JDK 21 installation:

```powershell
flutter config --jdk-dir "C:\Program Files\Java\jdk-21"
flutter doctor -v
```

```powershell
# Rebuild and install the debug APK
flutter build apk --debug --no-pub
flutter install --debug

# Release APK
flutter build apk --release --no-pub
```

`flutter install --debug` installs the APK already on disk. Rebuild it after
changing the source, or use `flutter run -d <device-id>` to build and launch the
current code in one step.

The release APK is `build/app/outputs/flutter-apk/app-release.apk`.

Release builds are signed with your own keystore when `android/key.properties`
exists, and fall back to debug signing for local test builds otherwise. Create
a keystore once and keep it somewhere safe outside Git:

```powershell
keytool -genkeypair -v -keystore "$env:USERPROFILE\animediabrah-release.jks" `
  -alias animediabrah -keyalg RSA -keysize 2048 -validity 10000
```

Then create `android/key.properties` (ignored by `.gitignore`) with:

```properties
storeFile=C:/Users/YOU/animediabrah-release.jks
storePassword=YOUR_STORE_PASSWORD
keyAlias=animediabrah
keyPassword=YOUR_KEY_PASSWORD
```

Never commit the keystore or `key.properties`. For transparency, include the
corresponding public certificate (`keytool -exportcert -rfc ...`) or rebuild
instructions in each release, since the MIT license lets anyone rebuild the
app with their own key.

## Windows builds (EXE and MSIX)

Run these commands from PowerShell at the repo root after fetching dependencies
and creating plugin junctions if required:

```powershell
flutter build windows --release --no-pub
& .\build\windows\x64\runner\Release\animediabrah.exe
```

For a portable EXE distribution, zip the entire
`build/windows/x64/runner/Release/` directory. The DLLs and `data/` folder must
stay next to the EXE. Leave out any `*.WebView2` browser data directory from
older builds. A target machine also needs the
[Microsoft Visual C++ x64 Redistributable](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist).

### Package an x64 MSIX

Install the Windows SDK and use a Visual Studio Developer PowerShell where
`MakeAppx.exe` and `SignTool.exe` are available. Build the release EXE first.
Stage its output with an MSIX manifest and correctly sized logo files:

```powershell
$stage = Join-Path $env:TEMP "AnimediaBrah-msix-$([guid]::NewGuid())"
New-Item -ItemType Directory -Path "$stage\Assets" | Out-Null
Get-ChildItem .\build\windows\x64\runner\Release -Exclude *.WebView2, *.pdb |
  Copy-Item -Destination $stage -Recurse

Add-Type -AssemblyName System.Drawing
$source = [System.Drawing.Image]::FromFile(
  (Resolve-Path .\assets\branding\icon_1024.png).Path
)
foreach ($size in 44, 50, 150) {
  $logo = [System.Drawing.Bitmap]::new($source, $size, $size)
  $logo.Save("$stage\Assets\Logo$size.png", [System.Drawing.Imaging.ImageFormat]::Png)
  $logo.Dispose()
}
$source.Dispose()

@'
<?xml version="1.0" encoding="utf-8"?>
<Package xmlns="http://schemas.microsoft.com/appx/manifest/foundation/windows10"
         xmlns:uap="http://schemas.microsoft.com/appx/manifest/uap/windows10"
         xmlns:rescap="http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities"
         IgnorableNamespaces="uap rescap">
  <Identity Name="AnimediaBrah" Publisher="CN=AnimediaBrah"
            Version="1.0.0.0" ProcessorArchitecture="x64"/>
  <Properties>
    <DisplayName>AnimediaBrah</DisplayName>
    <PublisherDisplayName>AnimediaBrah</PublisherDisplayName>
    <Logo>Assets\Logo50.png</Logo>
  </Properties>
  <Dependencies>
    <TargetDeviceFamily Name="Windows.Desktop"
                        MinVersion="10.0.19041.0" MaxVersionTested="10.0.22621.0"/>
  </Dependencies>
  <Resources><Resource Language="en-us"/></Resources>
  <Applications>
    <Application Id="App" Executable="animediabrah.exe"
                 EntryPoint="Windows.FullTrustApplication">
      <uap:VisualElements DisplayName="AnimediaBrah" Description="Reader and player"
                          Square150x150Logo="Assets\Logo150.png"
                          Square44x44Logo="Assets\Logo44.png"
                          BackgroundColor="transparent"/>
    </Application>
  </Applications>
  <Capabilities><rescap:Capability Name="runFullTrust"/></Capabilities>
</Package>
'@ | Set-Content "$stage\AppxManifest.xml" -Encoding UTF8

MakeAppx.exe pack /d "$stage" /p .\build\AnimediaBrah-x64.msix /o
```

Set the manifest `Publisher` to the exact subject of your signing certificate
before packing. For a local test, use a code-signing certificate trusted on the
test machine. For distribution, use your organization's signing process or the
Microsoft Store's assigned identity.

```powershell
# Use a matching signing certificate already installed in CurrentUser\My.
$thumbprint = 'YOUR_CERTIFICATE_THUMBPRINT'
SignTool.exe sign /fd SHA256 /sha1 $thumbprint .\build\AnimediaBrah-x64.msix
Add-AppxPackage .\build\AnimediaBrah-x64.msix
```

### Windows shortcuts and tray

| Shortcut | Action |
| --- | --- |
| `Ctrl+1` through `Ctrl+4` | Home, Library, Downloads, Profile |
| `Ctrl+K` | Search |
| `Ctrl+H` | History |
| `Ctrl+,` | Settings |
| `Alt+Left` | Back |

Resize the window to switch between the bottom navigation and sidebar. On wide
windows, title details show the cover and chapter list side by side. Closing
the window hides it to the notification area when the tray icon is available.
Click the icon to restore it, or right-click and choose **Quit** to exit.

## Project layout

```text
lib/
  app/        # app widget, router, shell-level wiring
  core/       # theme tokens, shared widgets, utilities
  data/       # local database, network, repository implementations
  domain/     # entities, repository contracts, use cases
  features/   # home, library, downloads, readers, player, settings
packages/
  extractors/ # plugin interface + site parsers (phase 2)
```

## Extractors

Site parsers live in the local package `packages/extractors`. Each one is a
`ContentExtractor` plugin; `ExtractorRegistry` picks the first plugin that
claims a URL, otherwise the generic HTML parser handles the page. The package
ships a complete walkthrough parser and no real sites.

See [docs/EXTRACTORS.md](docs/EXTRACTORS.md) for the contract, the sample
plugin, and how to register your own.

## Legal

AnimediaBrah does not host, include, or recommend any content source. It opens
links that the user provides and does not bypass DRM, paywalls, or logins.
Users are responsible for respecting copyright and the terms of the sites they
visit.

AnimediaBrah is an independent project and is not affiliated with or endorsed
by Brave, AniList, MyAnimeList, MangaUpdates, Google, mpv, FFmpeg, or Flutter.

To report abuse, illegal content, or a trademark problem, open an issue on the
project's GitHub repository. To report a security vulnerability, follow
[SECURITY.md](SECURITY.md) instead of filing a public issue. Privacy details
are in [PRIVACY.md](PRIVACY.md).

## License

AnimediaBrah is released under the [MIT License](LICENSE). Third-party fonts,
icons, playback libraries, and packages remain under their own licenses; see
[THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md), the files in
`assets/licenses/`, and **Settings → Open-source licenses** inside the app.
