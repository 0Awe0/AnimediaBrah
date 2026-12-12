import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/providers.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../domain/entities/library_entry.dart';
import '../../../../domain/entities/media_tracker.dart';

final _trackersProvider = StreamProvider.autoDispose
    .family<List<TrackerLink>, int>(
      (ref, libraryId) =>
          ref.watch(appDatabaseProvider).watchTrackers(libraryId),
    );

class TrackerSheet extends ConsumerWidget {
  const TrackerSheet({super.key, required this.entry});

  final LibraryEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stored = ref.watch(_trackersProvider(entry.id!));
    return SafeArea(
      top: false,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text('Track this title', style: context.textTheme.titleLarge),
          const Text(
            'Open a tracking site to update your list there. '
            'You can save the title page for next time.',
          ),
          if (stored.hasError)
            TextButton(
              onPressed: () => ref.invalidate(_trackersProvider(entry.id!)),
              child: const Text('Could not load saved links. Try again'),
            )
          else if (stored.asData case final links?)
            for (final tracker in MediaTracker.values)
              if (tracker.supports(entry.type))
                _trackerTile(context, ref, tracker, links.value),
          if (stored.isLoading) const LinearProgressIndicator(),
        ],
      ),
    );
  }

  Widget _trackerTile(
    BuildContext context,
    WidgetRef ref,
    MediaTracker tracker,
    List<TrackerLink> links,
  ) {
    final saved = links.where((link) => link.tracker == tracker).firstOrNull;
    return ListTile(
      title: Text(tracker.label),
      subtitle: Text(
        saved == null ? 'Search for this title' : 'Open saved title page',
      ),
      leading: const Icon(AppIcons.link),
      onTap: () async {
        final uri =
            tracker.titleUrl(saved?.url ?? '', entry.type) ??
            tracker.search(entry.title, entry.type);
        try {
          if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
            return;
          }
        } on Object {
          // Show the same message when the OS cannot open a browser.
        }
        if (context.mounted) {
          _message(context, 'Could not open ${tracker.label}.');
        }
      },
      trailing: IconButton(
        tooltip: 'Edit ${tracker.label} link',
        icon: const Icon(AppIcons.gear),
        onPressed: () => _edit(context, ref, tracker, saved?.url),
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    MediaTracker tracker,
    String? existing,
  ) async {
    var input = existing ?? '';
    final result = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          scrollable: true,
          title: Text('${tracker.label} title page'),
          content: TextFormField(
            initialValue: input,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(hintText: 'https://${tracker.host}/…'),
            onChanged: (value) => setState(() => input = value),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            if (existing != null)
              TextButton(
                onPressed: () => Navigator.pop(context, ''),
                child: const Text('Remove'),
              ),
            FilledButton(
              onPressed: tracker.titleUrl(input, entry.type) == null
                  ? null
                  : () => Navigator.pop(context, input.trim()),
              child: const Text('Save link'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !context.mounted) return;
    try {
      final db = ref.read(appDatabaseProvider);
      if (result.isEmpty) {
        await db.removeTracker(entry.id!, tracker);
      } else {
        await db.saveTracker(entry.id!, tracker, result);
      }
    } on Object {
      if (context.mounted) {
        _message(context, 'Could not update the tracker link.');
      }
    }
  }

  void _message(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
}
