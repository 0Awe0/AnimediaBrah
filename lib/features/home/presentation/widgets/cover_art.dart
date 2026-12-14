import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../home_preview.dart';

/// Code-drawn poster art: a soft gradient, two glow shapes, the title and a
/// thin progress bar. No network or bundled sample images required.
class CoverArt extends StatelessWidget {
  const CoverArt({
    super.key,
    required this.item,
    this.width = 156,
    this.showTitle = true,
    this.onTap,
  });

  final HomeItem item;
  final double width;
  final bool showTitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.cover);

    final art = SizedBox(
      width: width,
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: item.colors,
              ),
            ),
            child: InkWell(
              onTap: onTap,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned(
                    top: -width * 0.28,
                    right: -width * 0.24,
                    child: _GlowCircle(
                      size: width * 0.95,
                      color: Colors.white.withValues(alpha: 0.22),
                    ),
                  ),
                  Positioned(
                    bottom: width * 0.16,
                    left: -width * 0.34,
                    child: _GlowCircle(
                      size: width * 0.78,
                      color: Colors.black.withValues(alpha: 0.08),
                    ),
                  ),
                  if (item.artworkUrl case final artwork?)
                    Positioned.fill(
                      child: Image.network(
                        artwork,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.medium,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        loadingBuilder: (context, child, progress) =>
                            progress == null ? child : const SizedBox.shrink(),
                      ),
                    ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x141C122E),
                          Colors.transparent,
                          Color(0x8C1C122E),
                        ],
                        stops: [0, 0.45, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    top: AppSpacing.sm,
                    left: AppSpacing.sm,
                    child: _Badge(item: item),
                  ),
                  if (showTitle)
                    Positioned(
                      left: AppSpacing.sm,
                      right: AppSpacing.sm,
                      bottom: item.progress == null ? 12 : 16,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontFamily: AppTypography.sans,
                              fontSize: 14,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${item.type.label} · ${item.chapter}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: AppTypography.sans,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (item.progress != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: _CoverProgress(value: item.progress!),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: onTap != null,
      label:
          '${item.title}, ${item.type.label}, ${item.chapter}'
          '${item.progress != null ? ', ${(item.progress! * 100).round()} percent read' : ''}',
      child: ExcludeSemantics(child: art),
    );
  }
}

class _GlowCircle extends StatelessWidget {
  const _GlowCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.item});

  final HomeItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    if (item.badge != null) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: 3,
        ),
        decoration: BoxDecoration(
          color: colors.secondary,
          borderRadius: AppRadii.pillRadius,
        ),
        child: Text(
          item.badge!,
          style: context.textTheme.labelSmall?.copyWith(
            color: colors.onSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
    }

    if (item.downloaded) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: 3,
        ),
        decoration: BoxDecoration(
          color: colors.surface.withValues(alpha: 0.92),
          borderRadius: AppRadii.pillRadius,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.check, size: 12, color: colors.success),
            const SizedBox(width: 3),
            Text(
              'Offline',
              style: context.textTheme.labelSmall?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

class _CoverProgress extends StatelessWidget {
  const _CoverProgress({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return SizedBox(
      height: 4,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: Colors.white.withValues(alpha: 0.24)),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: value.clamp(0.0, 1.0),
            child: ColoredBox(color: colors.primary),
          ),
        ],
      ),
    );
  }
}
