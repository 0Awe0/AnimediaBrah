import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/library_filter.dart';

/// Scrollable pill tabs with live counts.
class LibraryTabBar extends StatelessWidget {
  const LibraryTabBar({
    super.key,
    required this.selected,
    required this.counts,
    required this.onSelected,
    this.sidePadding = AppSpacing.lg,
  });

  final LibraryTab selected;
  final Map<LibraryTab, int> counts;
  final ValueChanged<LibraryTab> onSelected;
  final double sidePadding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.symmetric(horizontal: sidePadding),
      child: Row(
        children: [
          for (final tab in LibraryTab.values) ...[
            _TabPill(
              key: Key('library-tab-${tab.name}'),
              label: tab.label,
              count: counts[tab] ?? 0,
              selected: tab == selected,
              onTap: () => onSelected(tab),
            ),
            if (tab != LibraryTab.values.last)
              const SizedBox(width: AppSpacing.xs),
          ],
        ],
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final foreground = selected ? colors.onPrimary : colors.textSecondary;

    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? colors.primary : colors.surface,
        borderRadius: AppRadii.pillRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: context.textTheme.labelLarge?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    color: selected
                        ? colors.onPrimary.withValues(alpha: 0.18)
                        : colors.surfaceMuted,
                    borderRadius: AppRadii.pillRadius,
                  ),
                  child: Text(
                    '$count',
                    style: context.textTheme.labelSmall?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
