# Third-party notices

AnimediaBrah is released under the MIT License (see [LICENSE](LICENSE)).
It depends on the following third-party software and assets. Full license
texts are included with the app under `assets/licenses/` and are available
in the app under **Settings → Open-source licenses**.

## Fonts and icons

- **Nunito** — Copyright 2014 The Nunito Project Authors
  (<https://github.com/googlefonts/nunito>), licensed under the SIL Open Font
  License, Version 1.1. See `assets/licenses/OFL-Nunito.txt`.
- **Merriweather** — Copyright 2020 The Merriweather Project Authors
  (<https://github.com/EbenSorkin/Merriweather4>), licensed under the SIL Open
  Font License, Version 1.1. See `assets/licenses/OFL-Merriweather.txt`.
- **Phosphor Icons** — Copyright (c) 2020-2021 Phosphor Icons, licensed under
  the MIT License. See `assets/licenses/Phosphor-MIT.txt`.

## Media playback

- **libmpv / mpv 0.42.0** — Copyright the mpv contributors, licensed under
  the GNU Lesser General Public License, version 2.1 or later
  (LGPL-2.1-or-later). The prebuilt libraries are built with GPL features
  disabled (`-Dgpl=false`). Source code: <https://github.com/mpv-player/mpv>.
  The build recipes include exact source pins and patches:
  - Android: [release binaries](https://github.com/labyrinth-apps/libmpv-builds/releases/tag/android-20261124-mpv0.42.0-ff9.1-g91bb513)
    and [build recipes and source pins](https://github.com/labyrinth-apps/libmpv-builds/tree/91bb513f1b6f53bc0859557925318a4131da4de8/android).
  - Windows: [release binaries](https://github.com/labyrinth-apps/libmpv-builds/releases/tag/windows-20261124-mpv0.42.0-ff9.1-g3fd3031)
    and [build recipes and source pins](https://github.com/labyrinth-apps/libmpv-builds/tree/3fd303172fd55a874232dd9bf4ff992f21afad51/windows).
  - License text: `assets/licenses/LGPL-2.1.txt`.
- **FFmpeg 9.1** — Copyright the FFmpeg developers, licensed under the GNU Lesser
  General Public License, version 3 (built with `--disable-gpl
  --enable-version3`). Source code: <https://ffmpeg.org>. License text:
  `assets/licenses/LGPL-3.0.txt`.
- **MediaKit Android plugin and JNI helper** — Adapted from `media_kit`
  (MIT). See `packages/media_kit_libs_android_video/LICENSE`.
- These libraries are loaded as separate shared libraries. You may replace
  the `libmpv` shared library in a release build with a compatible build of
  your own.

## Embedded browser

- **Microsoft Edge WebView2** — The Windows build includes `WebView2Loader.dll`
  from the Microsoft.Web.WebView2 SDK. Copyright (C) Microsoft Corporation,
  licensed under the BSD-style terms in `third_party/Microsoft.Web.WebView2-LICENSE.txt`.
  The WebView2 Runtime itself is installed and updated by Microsoft.

## Casting

- **flutter_chrome_cast** and the **Google Cast SDK / AndroidX MediaRouter**
  are used for optional casting. `flutter_chrome_cast` is distributed under
  the BSD 3-Clause License (see its package license in the Dart package
  notices). Use of Google Cast is also subject to Google's applicable
  terms and privacy policy.

## Dart and Flutter packages

Flutter and the Dart packages listed in `pubspec.yaml` / `pubspec.lock` are
distributed under their respective open-source licenses (MIT, BSD, and
Apache-2.0). Their notices are included automatically in the app's license
page and in the generated `NOTICES` asset.

## No affiliation

AnimediaBrah is not affiliated with or endorsed by Brave, AniList,
MyAnimeList, MangaUpdates, Google, mpv, FFmpeg, or Flutter. Names are used
only to describe compatibility or link to those services.
