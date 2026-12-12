import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../domain/entities/content_type.dart';
import '../../library/presentation/library_providers.dart';
import '../domain/activity_streak.dart';

final _activityDaysProvider = StreamProvider.autoDispose<List<int>>((ref) {
  return ref.watch(appDatabaseProvider).watchActivityDays();
});

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(libraryOverviewProvider);
    final days = ref.watch(_activityDaysProvider);
    final items = data.asData?.value;
    final activity = days.asData?.value;

    Widget body;
    if (data.hasError || days.hasError) {
      body = Center(
        child: FilledButton(
          onPressed: () {
            ref.invalidate(_activityDaysProvider);
            ref.invalidate(libraryEntriesProvider);
            ref.invalidate(libraryChaptersProvider);
            ref.invalidate(libraryHistoryProvider);
          },
          child: const Text('Could not load stats. Try again'),
        ),
      );
    } else if (items == null || activity == null) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      final streak = ActivityStreak.fromDays(
        activity,
        today: calendarDay(DateTime.now()),
      );
      final saved = {for (final type in ContentType.values) type: 0};
      final finished = {for (final type in ContentType.values) type: 0};
      for (final item in items) {
        final type = item.entry.type;
        saved[type] = saved[type]! + 1;
        finished[type] =
            finished[type]! +
            item.chapters.where((chapter) => chapter.readAt != null).length;
      }
      body = ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                children: [
                  AppLogo(
                    size: 64,
                    pose: streak.current > 0
                        ? MascotPose.celebrating
                        : MascotPose.sleepy,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    '${streak.current}-day streak',
                    style: context.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  Text('Best streak: ${streak.best} days'),
                  const SizedBox(height: AppSpacing.xs),
                  const Text(
                    'Read or watch a chapter to keep your streak going.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (final type in ContentType.values)
            ListTile(
              leading: Icon(
                type.isVideo ? AppIcons.television : AppIcons.bookOpen,
              ),
              title: Text(type.label),
              subtitle: Text(
                '${saved[type]} saved · ${finished[type]} '
                '${type.isVideo ? 'episodes watched' : 'chapters read'}',
              ),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Stats and streaks')),
      body: body,
    );
  }
}
