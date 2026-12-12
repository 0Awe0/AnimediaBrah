import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../domain/entities/content_type.dart';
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
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.textTheme.bodySmall?.copyWith(
            color: colors.textSecondary,
            height: 1.2,
          ),
        ),
      ],
    );

    return Semantics(
      button: true,
      label: _semanticLabel,
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadii.cardRadius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onMenu,
          borderRadius: AppRadii.cardRadius,
          child: card,
        ),
      ),
    );
  }

  Widget _buildCover(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.cover);
    final glow = _paletteFor(item.entry.type, item.entry.title);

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
              _iconFor(item.entry.type),
              size: 54,
              color: Colors.white.withValues(alpha: 0.22),
            ),
          ),
          if (item.entry.coverUrl != null)
            Image.network(
              item.entry.coverUrl!,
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
                Flexible(child: _typeBadge(context)),
                if (item.entry.isAdult) ...[
                  const SizedBox(width: AppSpacing.xxs),
                  _adultBadge(context),
                ],
                const Spacer(),
                _menuButton(context),
              ],
            ),
          ),
          if (item.hasDownloads)
            Positioned(
              left: AppSpacing.xs,
              right: AppSpacing.xs,
              bottom: AppSpacing.sm,
              child: Align(
                alignment: Alignment.centerLeft,
                child: _offlineBadge(context),
              ),
            ),
          if (item.hasUpdates)
            Positioned(
              right: AppSpacing.xs,
              bottom: AppSpacing.sm,
              child: _updateBadge(context),
            ),
          if (item.isStarted)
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
          Icon(_iconFor(item.entry.type), size: 11, color: colors.primary),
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
          Text(
            item.downloadedCount == 1
                ? 'Offline'
                : '${item.downloadedCount} offline',
            style: context.textTheme.labelSmall?.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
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
          Text(
            '${item.newChapterCount} new',
            style: context.textTheme.labelSmall?.copyWith(
              color: colors.onPrimary,
              fontWeight: FontWeight.w800,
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
      child: InkWell(
        onTap: onMenu,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(AppIcons.dotsThree, size: 16, color: colors.textPrimary),
        ),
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

IconData _iconFor(ContentType type) {
  return switch (type) {
    ContentType.manga => AppIcons.image,
    ContentType.novel => AppIcons.bookOpen,
    ContentType.anime => AppIcons.television,
  };
}

/// Soft gradient art per content type, nudged by the title so neighbouring
/// covers do not look identical.
List<Color> _paletteFor(ContentType type, String title) {
  final palettes = switch (type) {
    ContentType.manga => const [
      [Color(0xFFB23A7A), Color(0xFF6B3FA0)],
      [Color(0xFFA8448C), Color(0xFF4B4FA8)],
      [Color(0xFF8C3A9E), Color(0xFFB24A6B)],
    ],
    ContentType.novel => const [
      [Color(0xFF3F6BB2), Color(0xFF6B3FA0)],
      [Color(0xFF40699E), Color(0xFF9E4A8C)],
      [Color(0xFF4B4FA8), Color(0xFF3F8CB2)],
    ],
    ContentType.anime => const [
      [Color(0xFF8A3A9E), Color(0xFF3F4FA8)],
      [Color(0xFF6B3FA0), Color(0xFFB24A6B)],
      [Color(0xFF3F5BB2), Color(0xFF8C3A9E)],
    ],
  };

  return palettes[title.hashCode.abs() % palettes.length];
}
