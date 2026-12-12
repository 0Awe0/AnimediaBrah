import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../home_preview.dart';
import 'cover_art.dart';

/// One titled horizontal shelf of poster cards.
class HomeMediaRow extends StatelessWidget {
  const HomeMediaRow({
    super.key,
    required this.title,
    required this.items,
    required this.sidePadding,
    required this.onItemTap,
    this.trailingLabel,
  });

  final String title;
  final List<HomeItem> items;
  final double sidePadding;
  final ValueChanged<HomeItem> onItemTap;
  final String? trailingLabel;

  static const double coverWidth = 150;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: sidePadding),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: context.textTheme.titleLarge),
                ),
              ),
              if (trailingLabel != null)
                Text(
                  trailingLabel!,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: coverWidth * 4 / 3,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: sidePadding),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, index) {
              final item = items[index];
              return CoverArt(
                item: item,
                width: coverWidth,
                onTap: () => onItemTap(item),
              );
            },
          ),
        ),
      ],
    );
  }
}
