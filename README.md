# AnimediaBrah

A cozy, universal reader and player for Android and Windows, built with Flutter.

Paste a link to a web page and AnimediaBrah opens it as a manga chapter, a novel
chapter, or an anime episode — then keeps it available offline. No catalog ships
with the app: you bring the links, and the app reads the page you give it.

## What you can do

- Read manga and novels, or play anime from compatible user-supplied links.
- Save chapters and episodes for offline use. Find saved titles, chapters, and
  source links with global search, or send a query to a selected source site
  that exposes a compatible search form.
- Organize watchlists and reading lists, revisit history, and track activity
  streaks. Link out to AniList, MyAnimeList, or MangaUpdates to update your
  list on the tracker site.
- Keep separate local profiles with optional PINs, and move your library with
  JSON files. A backup includes progress and bookmarks; downloaded media stays
  on the device.

## Releases

| Phase | Scope | Tag |
| --- | --- | --- |
| 1 | Foundation: theme system, navigation shell, home screen | `v0.1.0` |
| 2 | Link import: database, extractors, in-app browser | `v0.2.0` |
| 3 | Readers and player | `v0.3.0` |
| 4 | Downloads and library | `v0.4.0` |
| 5 | Extras and polish | `v1.0.0` |
| 6 | Page-role detection, rendered imports, type corrections | `v1.1.0` |

## Importing a link

Open the in-app browser, find the page you are allowed to access, then tap
**Add to library**. The app reads the rendered page first, then falls back to a
plain HTTP fetch if the page cannot be captured. The preview shows what was
found and lets you correct the content type (manga, novel, or anime) and whether
the page is a chapter or a chapter list.

A series page with no chapter links imports with an empty list and a warning;
the app no longer invents a "Chapter 1" from cover images. You can change a
saved title's type later from its details screen, and failed reader loads offer
**Open in browser** so the original page is still reachable.

Only add pages you have the right to access. The app saves the link and chapter
list, not the content itself.

The in-app browser restricts top-level navigation to web addresses and denies
requests for device permissions. On Windows and Android, it blocks website
file downloads and attempts to open external apps. Saving supported media
through the library's own download controls still works. On Android it also
enables WebView Safe Browsing, blocks mixed content and third-party cookies,
and filters requests to several common advertising and tracking domains.
Protection varies by platform and does not include Brave Shields filter lists.

If a saved title is missing chapters or episodes, reopen its series page,
expand the list if the site offers that option, and import it again as a
**Chapter list**. Series imports and update checks keep previously saved
chapters. The importer can only add links it can find on the page it reads.

## Design

Soft kawaii meets dark cinematic: a deep plum-black base, glow-friendly cover
art, fully rounded shapes, pastel pink and lilac accents, and the AnimediaBrah
mascot — a smiling open book in a coral play-button hat.

All color, radius, spacing, and type tokens live in
`lib/core/theme/app_theme.dart`, so the look can be changed in one place.
Dark, light, and AMOLED variants share the same accent palette.

## Getting started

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

## Android builds (APK and AAB)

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
# Installable test APK
flutter build apk --debug --no-pub
adb install -r build\app\outputs\flutter-apk\app-debug.apk

# Release APK and Play Store bundle
flutter build apk --release --no-pub
flutter build appbundle --release --no-pub
```

The release APK is `build/app/outputs/flutter-apk/app-release.apk`; the bundle
is `build/app/outputs/bundle/release/app-release.aab`. Use an APK for side-loading
and an AAB for Google Play. The repo uses debug signing for local release
builds. Before publishing, follow Flutter's [Android signing instructions](https://docs.flutter.dev/deployment/android#sign-the-app)
to install an upload key and replace the debug `signingConfig` in
`android/app/build.gradle.kts`. Keep the keystore and signing credentials out of Git.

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
[Microsoft Visual C++ x64 Redistributable](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist)
and the [WebView2 Evergreen Runtime](https://developer.microsoft.com/en-us/microsoft-edge/webview2/)
for in-app browsing.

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
links that the user provides and does not bypass DRM or paywalls. Users are
responsible for respecting copyright and the terms of the sites they visit.

## License

License terms are not final yet. See [LICENSE](LICENSE).
