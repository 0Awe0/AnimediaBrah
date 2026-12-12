import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../domain/entities/collection.dart';

/// A soft, bookish card for one collection shelf.
class CollectionCard extends StatelessWidget {
  const CollectionCard({
    super.key,
    required this.collection,
    this.onTap,
    this.onMenu,
  });

  final Collection collection;
  final VoidCallback? onTap;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final palette = _paletteFor(collection.name);

    return Material(
      color: colors.surface,
      borderRadius: AppRadii.cardRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              _spines(palette),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      collection.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      collection.countLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: ValueKey('collection-menu-${collection.id}'),
                tooltip: 'Collection options',
                visualDensity: VisualDensity.compact,
                onPressed: onMenu,
                icon: Icon(
                  AppIcons.dotsThree,
                  size: 19,
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _spines(List<Color> palette) {
    return SizedBox(
      width: 54,
      height: 62,
      child: Stack(
        children: [
          Positioned(left: 16, top: 0, child: _spine(palette[1], 16, 62)),
          Positioned(left: 0, top: 6, child: _spine(palette[0], 18, 56)),
          Positioned(left: 30, top: 12, child: _spine(palette[2], 14, 50)),
          Positioned(
            left: 8,
            top: 18,
            child: Icon(
              AppIcons.books,
              size: 20,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }

  Widget _spine(Color color, double width, double height) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }
}

List<Color> _paletteFor(String name) {
  const palettes = [
    [Color(0xFFB23A7A), Color(0xFF6B3FA0), Color(0xFF4B4FA8)],
    [Color(0xFF40699E), Color(0xFF9E4A8C), Color(0xFF3F6BB2)],
    [Color(0xFF8A3A9E), Color(0xFF3F8CB2), Color(0xFFB24A6B)],
  ];
  return palettes[name.hashCode.abs() % palettes.length];
}
