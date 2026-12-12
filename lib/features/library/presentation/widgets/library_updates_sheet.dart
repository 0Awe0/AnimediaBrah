import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/library_item.dart';
import '../library_providers.dart';
import '../update_providers.dart';

/// Bottom sheet for checking updates and tuning their notifications.
class LibraryUpdatesSheet extends ConsumerWidget {
  const LibraryUpdatesSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final check = ref.watch(updateCheckProvider);
    final preferences = ref.watch(updatePreferencesProvider);
    final items = ref.watch(libraryOverviewProvider).asData?.value;
    final pending = _pendingCount(items ?? const []);
    final result = check.result;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 580),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.16),
                    borderRadius: AppRadii.thumbRadius,
                  ),
                  child: Icon(AppIcons.bell, color: colors.primary, size: 22),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Library updates',
                        style: context.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _summary(check, pending),
                        style: context.textTheme.bodySmall?.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              key: const Key('updates-check-now'),
              onPressed: check.checking
                  ? null
                  : () => ref.read(updateCheckProvider.notifier).checkNow(),
              icon: check.checking
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.onPrimary,
                      ),
                    )
                  : const Icon(AppIcons.arrowClockwise, size: 18),
              label: Text(
                check.checking ? 'Checking your sources…' : 'Check now',
              ),
            ),
            if (check.error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              _Message(
                icon: AppIcons.warningCircle,
                color: colors.error,
                text: check.error!,
              ),
            ],
            if (result != null && result.failures.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              _Message(
                icon: AppIcons.info,
                color: colors.textSecondary,
                text: _failureLine(result.failures.map((f) => f.entry.title)),
              ),
            ],
            if (result != null && result.updates.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'What is new',
                style: context.textTheme.labelLarge?.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              for (final update in result.updates)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(AppIcons.sparkle, color: colors.primary),
                  title: Text(
                    update.entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    _entryUpdateLine(
                      update.newChapterCount,
                      update.newChapterTitles,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            const SizedBox(height: AppSpacing.xs),
            const Divider(),
            SwitchListTile.adaptive(
              key: const Key('updates-notifications-switch'),
              contentPadding: EdgeInsets.zero,
              secondary: Icon(AppIcons.notification, color: colors.primary),
              title: const Text('New chapter alerts'),
              subtitle: const Text('Show a system notification after a check'),
              value: preferences.notificationsEnabled,
              onChanged: (value) async {
                final granted = await ref
                    .read(updatePreferencesProvider.notifier)
                    .setNotificationsEnabled(value);
                if (!granted && context.mounted) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Notifications are blocked. Allow them in system '
                          'settings, then try again.',
                        ),
                      ),
                    );
                }
              },
            ),
            SwitchListTile.adaptive(
              key: const Key('updates-auto-check-switch'),
              contentPadding: EdgeInsets.zero,
              secondary: Icon(AppIcons.clock, color: colors.primary),
              title: const Text('Check automatically'),
              subtitle: const Text('Refresh when the library opens and daily'),
              value: preferences.autoCheck,
              onChanged: ref
                  .read(updatePreferencesProvider.notifier)
                  .setAutoCheck,
            ),
          ],
        ),
      ),
    );
  }

  int _pendingCount(List<LibraryItem> items) {
    return items.fold(0, (total, item) => total + item.newChapterCount);
  }

  String _summary(UpdateCheckState check, int pending) {
    if (check.checking) {
      return 'Looking for fresh chapters and episodes.';
    }
    final result = check.result;
    if (result != null) {
      if (result.newChapterCount > 0) {
        final count = result.newChapterCount;
        final word = count == 1 ? 'chapter' : 'chapters';
        return '$count new $word found.';
      }
      if (result.failures.isNotEmpty) {
        return 'Checked ${result.checkedCount} titles with a few hiccups.';
      }
      if (pending > 0) {
        final word = pending == 1 ? 'chapter' : 'chapters';
        return '$pending new $word waiting for you.';
      }
      return 'You are all caught up.';
    }
    if (pending > 0) {
      final word = pending == 1 ? 'chapter' : 'chapters';
      return '$pending new $word waiting for you.';
    }
    return 'Check your saved pages for new chapters and episodes.';
  }

  String _entryUpdateLine(int count, List<String> titles) {
    final word = count == 1 ? 'chapter' : 'chapters';
    if (titles.isEmpty) {
      return '$count new $word';
    }
    return '$count new $word · ${titles.join(', ')}';
  }

  String _failureLine(Iterable<String> titles) {
    final names = titles.take(3).join(', ');
    final more = titles.length > 3 ? ' and more' : '';
    return "Couldn't check $names$more.";
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: context.textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
