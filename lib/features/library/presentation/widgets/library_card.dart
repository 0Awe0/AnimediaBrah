import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/content_artwork.dart';
import '../../domain/library_item.dart';

/// A poster card with content, favorite, adult, offline, and progress badges.
class LibraryCard extends StatelessWidget {
  const LibraryCard({super.key, required this.item, this.onTap, this.onMenu});

  final LibraryItem item;
  final VoidCallback? onTap;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    final card = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _buildCover(context)),
        const SizedBox(height: AppSpacing.xs),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                item.entry.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.textTheme.titleSmall?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ),
            if (item.isFavorite) ...[
              const SizedBox(width: AppSpacing.xxs),
              Icon(AppIcons.heart, size: 15, color: colors.primary),
            ],
          ],
        ),
        const SizedBox(height: 2),
        Text(
          item.statusLabel,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: context.textTheme.bodySmall?.copyWith(
            color: colors.textSecondary,
            height: 1.25,
          ),
        ),
      ],
    );

    return Semantics(
      button: onTap != null,
      label: _semanticLabel,
      child: ExcludeSemantics(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            onLongPress: onMenu,
            borderRadius: AppRadii.cardRadius,
            child: card,
          ),
        ),
      ),
    );
  }

  Widget _buildCover(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.cover);
    final glow = contentPalette(item.entry.type, item.entry.title);
    final cover = item.entry.coverUrl?.trim();
    final chapterArt = item.chapters.reversed
        .map((chapter) => chapter.thumbnailUrl?.trim())
        .firstWhere((url) => url != null && url.isNotEmpty, orElse: () => null);
    final artwork = cover != null && cover.isNotEmpty ? cover : chapterArt;

    return ClipRRect(
      borderRadius: radius,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: glow,
              ),
            ),
          ),
          Center(
            child: Icon(
              contentIcon(item.entry.type),
              size: 54,
              color: Colors.white.withValues(alpha: 0.22),
            ),
          ),
          if (artwork != null)
            Image.network(
              artwork,
              fit: BoxFit.cover,
              filterQuality: FilterQuality.medium,
              errorBuilder: (context, error, stackTrace) =>
                  const SizedBox.shrink(),
              loadingBuilder: (context, child, progress) =>
                  progress == null ? child : const SizedBox.shrink(),
            ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0x99140E22)],
              ),
            ),
          ),
          Positioned(
            top: AppSpacing.xs,
            left: AppSpacing.xs,
            right: AppSpacing.xs,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _typeBadge(context),
                      if (item.entry.isAdult) ...[
                        const SizedBox(height: AppSpacing.xxs),
                        _adultBadge(context),
                      ],
                    ],
                  ),
                ),
                if (onMenu != null) _menuButton(context),
              ],
            ),
          ),
          if (item.hasDownloads || item.hasUpdates)
            Positioned(
              left: AppSpacing.xs,
              right: AppSpacing.xs,
              bottom: AppSpacing.sm,
              child: Wrap(
                alignment: item.hasDownloads
                    ? WrapAlignment.spaceBetween
                    : WrapAlignment.end,
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xxs,
                children: [
                  if (item.hasDownloads) _offlineBadge(context),
                  if (item.hasUpdates) _updateBadge(context),
                ],
              ),
            ),
          if (item.hasProgress)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _CoverProgress(value: item.progress),
            ),
        ],
      ),
    );
  }

  Widget _typeBadge(BuildContext context) {
    final colors = context.colors;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: colors.surface.withValues(alpha: 0.9),
        borderRadius: AppRadii.pillRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(contentIcon(item.entry.type), size: 11, color: colors.primary),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              item.typeLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelSmall?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _adultBadge(BuildContext context) {
    final colors = context.colors;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      decoration: BoxDecoration(
        color: colors.error,
        borderRadius: AppRadii.pillRadius,
      ),
      child: Text(
        '18+',
        style: context.textTheme.labelSmall?.copyWith(
          color: colors.onError,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _offlineBadge(BuildContext context) {
    final colors = context.colors;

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
          Icon(AppIcons.check, size: 11, color: colors.success),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              item.downloadedCount == 1
                  ? 'Offline'
                  : '${item.downloadedCount} offline',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelSmall?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _updateBadge(BuildContext context) {
    final colors = context.colors;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
      decoration: BoxDecoration(
        color: colors.primary,
        borderRadius: AppRadii.pillRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.sparkle, size: 10, color: colors.onPrimary),
          const SizedBox(width: 2),
          Flexible(
            child: Text(
              '${item.newChapterCount} new',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelSmall?.copyWith(
                color: colors.onPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _menuButton(BuildContext context) {
    final colors = context.colors;

    return Material(
      color: Colors.black.withValues(alpha: 0.42),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        tooltip: 'Options for ${item.entry.title}',
        onPressed: onMenu,
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        icon: Icon(AppIcons.dotsThree, size: 16, color: colors.textPrimary),
      ),
    );
  }

  String get _semanticLabel {
    final parts = <String>[
      item.entry.title,
      item.typeLabel,
      item.statusLabel,
      if (item.isFavorite) 'Favorite',
      if (item.entry.isAdult) 'Adult',
      if (item.hasDownloads) '${item.downloadedCount} downloaded',
      if (item.hasUpdates) '${item.newChapterCount} new chapters',
    ];
    return parts.join(', ');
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
