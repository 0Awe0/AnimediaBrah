import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';

const _privacySections = <(String, String)>[
  (
    'Your data stays on your device',
    'AnimediaBrah has no accounts, analytics, advertising, telemetry, or '
        'crash reporting. Your library, progress, bookmarks, collections, '
        'activity history, downloads, profiles, and settings are stored only '
        'on this device.',
  ),
  (
    'Profile PINs and backups',
    'A profile PIN is stored only as a PBKDF2-HMAC-SHA256 verifier. It locks '
        'the profile screen inside the app; it does not encrypt the database, '
        'downloads, or backups. Backup and library JSON files are plaintext '
        'and are created only when you export them, so store or share them '
        'carefully.',
  ),
  (
    'When the app uses the network',
    'The app fetches pages you add or open, and the images, text, video, or '
        'audio those pages reference, without running page scripts. If '
        'automatic update checks are enabled, saved series pages are re-fetched '
        'to look for new chapters; you can turn this off under Library '
        'updates. Optional online source search opens the source you choose in '
        'Brave with your query. Links open in Brave only after you tap Open in '
        'Brave.',
  ),
  (
    'Cast and text-to-speech',
    'Optional casting uses Google Cast on your local network and may involve '
        'Google Play services under Google\'s own terms. Text-to-speech uses '
        'your device\'s system TTS engine. The developers receive no data from '
        'your use of the app. Requests to sites you choose are subject to '
        'those sites\' own privacy practices.',
  ),
  (
    'Adult titles and contact',
    'Titles marked as adult are hidden by default and require an "I am an '
        'adult" confirmation to show. AnimediaBrah ships no catalog. Questions '
        'or requests can be raised through the project\'s GitHub issues page. '
        'The current policy lives in PRIVACY.md in the repository.',
  ),
];

/// Plain-language privacy summary that works offline.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              for (final section in _privacySections) ...[
                Semantics(
                  header: true,
                  child: Text(
                    section.$1,
                    style: context.textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(section.$2),
                const SizedBox(height: AppSpacing.lg),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
