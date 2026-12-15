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

AnimediaBrah opens web pages in the installed Brave browser on Windows and
Android. Install Brave separately; the app leaves your system browser setting
as it is. To import, copy the series or chapter link from Brave and paste it into
AnimediaBrah (or use **Share → AnimediaBrah** on Android). Select **Add this link
to library** to fetch the page as HTML without running its scripts. You can
correct the content type and page mode in the preview.

A series page with no chapter links shows a warning and cannot be saved as a
chapter list. You can change a
saved title's type later from its details screen, and failed reader loads offer
**Open in browser** so the original page is still reachable.

Only add pages you have the right to access. The app saves the link and chapter
list, not the content itself.

Series imports and update checks keep previously saved chapters. Chapter lists
that are only available after JavaScript runs in Brave may be missing from the
HTML the importer reads.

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
# Rebuild and install the debug APK
flutter build apk --debug --no-pub
flutter install --debug

# Release APK and Play Store bundle
flutter build apk --release --no-pub
flutter build appbundle --release --no-pub
```

`flutter install --debug` installs the APK already on disk. Rebuild it after
changing the source, or use `flutter run -d <device-id>` to build and launch the
current code in one step.

The release APK is `build/app/outputs/flutter-apk/app-release.apk`; the bundle
is `build/app/outputs/bundle/release/app-release.aab`. Use an APK for GitHub
Releases side-loading and an AAB only if you also publish to a store.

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
