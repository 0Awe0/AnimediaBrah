import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../app_destinations.dart';

/// Floating pill navigation for phones, as specified by the design system.
class PillBottomNav extends StatelessWidget {
  const PillBottomNav({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Material(
            color: colors.surface,
            shape: const StadiumBorder(),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                children: [
                  for (var index = 0; index < appDestinations.length; index++)
                    Expanded(
                      child: _PillNavButton(
                        destination: appDestinations[index],
                        selected: index == currentIndex,
                        onTap: () => onSelect(index),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillNavButton extends StatelessWidget {
  const _PillNavButton({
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

    return Tooltip(
      message: destination.label,
      child: Semantics(
        button: true,
        selected: selected,
        label: '${destination.label} tab',
        child: InkWell(
          key: ValueKey(destination.navKey),
          onTap: onTap,
          borderRadius: AppRadii.pillRadius,
          child: AnimatedContainer(
            duration: reduceMotion ? Duration.zero : AppMotion.standard,
            curve: AppMotion.curve,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? colors.primary : Colors.transparent,
              borderRadius: AppRadii.pillRadius,
            ),
            child: AnimatedScale(
              duration: reduceMotion ? Duration.zero : AppMotion.quick,
              curve: AppMotion.curve,
              scale: selected ? 1.06 : 1,
              child: Icon(
                destination.icon,
                size: 22,
                color: selected ? colors.onPrimary : colors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
