import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../home_preview.dart';
import 'cover_art.dart';

/// Featured / last-watched card with the one pink action on the screen.
class HomeHeroCard extends StatelessWidget {
  const HomeHeroCard({super.key, required this.item, required this.onPlay});

  final FeaturedItem item;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final reduceMotion = context.reduceMotion;

    final card = Material(
      color: colors.surfaceRaised,
      borderRadius: AppRadii.heroRadius,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            top: -80,
            right: -50,
            child: _HeroGlow(
              size: 230,
              color: colors.primary.withValues(alpha: 0.34),
            ),
          ),
          Positioned(
            bottom: -110,
            left: -60,
            child: _HeroGlow(
              size: 240,
              color: colors.secondary.withValues(alpha: 0.22),
            ),
          ),
          SizedBox(
            height:
                208 +
                (MediaQuery.textScalerOf(context).scale(20) - 20).clamp(0, 52) *
                    5,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final coverWidth = constraints.maxWidth < 360 ? 82.0 : 104.0;

                return Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _ContinueChip(type: item.type),
                            const Spacer(),
                            Text(
                              item.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: context.textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              item.meta,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            FilledButton.icon(
                              onPressed: onPlay,
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 44),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                ),
                              ),
                              icon: const Icon(AppIcons.play, size: 18),
                              label: Text(
                                item.episodeLabel,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      ExcludeSemantics(
                        child: Transform.rotate(
                          angle: -0.04,
                          child: CoverArt(
                            item: HomeItem(
                              title: item.title,
                              type: item.type,
                              chapter: item.episodeLabel,
                              colors: item.colors,
                            ),
                            width: coverWidth,
                            showTitle: false,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: reduceMotion ? Duration.zero : AppMotion.gentle,
      curve: AppMotion.softCurve,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - value)),
            child: child,
          ),
        );
      },
      child: card,
    );
  }
}

class _ContinueChip extends StatelessWidget {
  const _ContinueChip({required this.type});

  final HomeContentType type;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: colors.background.withValues(alpha: 0.4),
        borderRadius: AppRadii.pillRadius,
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.playCircle, size: 14, color: colors.accentText),
            const SizedBox(width: 5),
            Text(
              type == HomeContentType.anime
                  ? 'Continue watching'
                  : 'Continue reading',
              style: context.textTheme.labelSmall?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroGlow extends StatelessWidget {
  const _HeroGlow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
      ),
    );
  }
}
