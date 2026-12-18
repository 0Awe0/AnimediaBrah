import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../reader_settings.dart';

/// Toggles the shared chapter order between newest first and oldest first.
class ChapterSortButton extends ConsumerWidget {
  const ChapterSortButton({super.key, this.tooltip = 'Sort chapters'});

  final String tooltip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(
      readerSettingsProvider.select((settings) => settings.chapterOrder),
    );
    return Tooltip(
      message: tooltip,
      child: TextButton.icon(
        onPressed: () => ref
            .read(readerSettingsProvider.notifier)
            .setChapterOrder(order.toggled),
        icon: const Icon(AppIcons.arrowsVertical, size: 18),
        label: Text(order.label),
      ),
    );
  }
}
