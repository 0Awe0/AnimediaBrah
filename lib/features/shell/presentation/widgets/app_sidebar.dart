import 'package:material_ui/material_ui.dart';

import '../../../../core/constants/app_info.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_logo.dart';
import '../app_destinations.dart';

/// Desktop / tablet navigation rail with the same pink pill treatment as the
/// phone bottom bar.
class AppSidebar extends StatelessWidget {
  const AppSidebar({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      key: const ValueKey('side-nav'),
      width: 248,
      color: colors.surface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    const AppLogo(size: 40),
                    const SizedBox(width: AppSpacing.sm),
                    Flexible(
                      child: Text(
                        AppInfo.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.wordmark.copyWith(
                          fontSize: 20,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              for (var index = 0; index < appDestinations.length; index++) ...[
                _SideNavButton(
                  destination: appDestinations[index],
                  selected: index == currentIndex,
                  onTap: () => onSelect(index),
                ),
                const SizedBox(height: AppSpacing.xxs),
              ],
              const Spacer(),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                child: Text(
                  'Version ${AppInfo.version}',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideNavButton extends StatelessWidget {
  const _SideNavButton({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final AppDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final reduceMotion = context.reduceMotion;

    return Semantics(
      button: true,
      selected: selected,
      label: '${destination.label} tab',
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadii.pillRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey(destination.navKey),
          onTap: onTap,
          borderRadius: AppRadii.pillRadius,
          child: AnimatedContainer(
            duration: reduceMotion ? Duration.zero : AppMotion.standard,
            curve: AppMotion.curve,
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: BoxDecoration(
              color: selected ? colors.primary : Colors.transparent,
              borderRadius: AppRadii.pillRadius,
            ),
            child: Row(
              children: [
                Icon(
                  destination.icon,
                  size: 21,
                  color: selected ? colors.onPrimary : colors.textSecondary,
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  destination.label,
                  style: context.textTheme.labelLarge?.copyWith(
                    color: selected ? colors.onPrimary : colors.textPrimary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
