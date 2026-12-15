import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_info.dart';

bool _bundledLicensesRegistered = false;

const _bundledNotices = <String, String>{
  'Nunito (SIL Open Font License 1.1)':
      'assets/licenses/OFL-Nunito.txt',
  'Merriweather (SIL Open Font License 1.1)':
      'assets/licenses/OFL-Merriweather.txt',
  'Phosphor Icons (MIT)': 'assets/licenses/Phosphor-MIT.txt',
  'libmpv / mpv (LGPL-2.1-or-later)': 'assets/licenses/LGPL-2.1.txt',
  'FFmpeg (LGPL-3.0)': 'assets/licenses/LGPL-3.0.txt',
};

/// Adds the licenses of bundled fonts, icons, libmpv, and FFmpeg to Flutter's
/// license registry so they appear next to the Dart package notices.
void registerBundledLicenses() {
  if (_bundledLicensesRegistered) return;
  _bundledLicensesRegistered = true;
  LicenseRegistry.addLicense(() async* {
    for (final entry in _bundledNotices.entries) {
      try {
        final text = await rootBundle.loadString(entry.value);
        yield LicenseEntryWithLineBreaks([entry.key], text);
      } on Object {
        yield LicenseEntryWithLineBreaks([
          entry.key,
        ], 'License text unavailable (${entry.value}).');
      }
    }
    yield const LicenseEntryWithLineBreaks(
      ['libmpv / FFmpeg source and relinking'],
      'libmpv and FFmpeg are loaded as separate shared libraries and are '
          'built with GPL features disabled (media_kit recipes use '
          '-Dgpl=false and FFmpeg --disable-gpl --enable-version3). You may '
          'replace those shared libraries with compatible builds of your own. '
          'Sources: https://github.com/mpv-player/mpv and https://ffmpeg.org. '
          'Build recipes: https://github.com/media-kit/libmpv-android-video-build '
          'and https://github.com/media-kit/libmpv-win32-video-build.',
    );
  });
}

/// Shows the app's own terms followed by every third-party package and asset
/// license registered with Flutter.
class LicensesScreen extends StatelessWidget {
  const LicensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    registerBundledLicenses();
    return const LicensePage(
      applicationName: AppInfo.name,
      applicationVersion: AppInfo.version,
      applicationLegalese:
          'MIT licensed. Not affiliated with Brave, AniList, MyAnimeList, '
          'MangaUpdates, Google, mpv, FFmpeg, or Flutter.',
    );
  }
}
