import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';

class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.onNotifications, this.onSearch});

  final VoidCallback onNotifications;
  final VoidCallback? onSearch;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Row(
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'AnimediaBrah',
                  style: AppTypography.wordmark.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(AppIcons.sparkle, size: 18, color: colors.primary),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        if (onSearch != null) ...[
          Material(
            color: colors.surface,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: IconButton(
              key: const Key('home-search'),
              tooltip: 'Search your library',
              onPressed: onSearch,
              icon: Icon(AppIcons.magnifyingGlass, color: colors.textPrimary),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
        Material(
          color: colors.surface,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: IconButton(
            tooltip: 'Notifications',
            onPressed: onNotifications,
            icon: Icon(AppIcons.bell, color: colors.textPrimary),
          ),
        ),
      ],
    );
  }
}
