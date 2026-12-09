# AnimediaBrah

A cozy, universal reader and player for Android and Windows, built with Flutter.

Paste a link to a web page and AnimediaBrah opens it as a manga chapter, a novel
chapter, or an anime episode — then keeps it available offline. No catalog ships
with the app: you bring the links, and the app reads the page you give it.

## Status

The project is built in phases. This README grows with it.

| Phase | Scope | Tag |
| --- | --- | --- |
| 1 | Foundation: theme system, navigation shell, home screen | `v0.1.0` |
| 2 | Link import: database, extractors, in-app browser | `v0.2.0` |
| 3 | Readers and player | `v0.3.0` |
| 4 | Downloads and library | `v0.4.0` |
| 5 | Extras and polish | `v1.0.0` |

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
- Android SDK for Android builds
- Visual Studio 2022 with the "Desktop development with C++" workload for
  Windows builds

```sh
flutter pub get
flutter run -d windows   # or: flutter run -d <android-device-id>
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

Build steps for APK/AAB and MSIX/EXE are documented in phase 5.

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
