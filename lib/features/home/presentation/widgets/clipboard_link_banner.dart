import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';

/// A quiet offer to open a link found on the clipboard.
class ClipboardLinkBanner extends StatelessWidget {
  const ClipboardLinkBanner({
    super.key,
    required this.uri,
    required this.onOpen,
    required this.onDismiss,
  });

  final Uri uri;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  String get _displayLink {
    final host = uri.host.replaceFirst(RegExp(r'^www\.'), '');
    final path = uri.path == '/' ? '' : uri.path;
    return '$host$path';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Material(
      color: colors.surfaceMuted,
      borderRadius: AppRadii.cardRadius,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.xs,
          AppSpacing.sm,
        ),
        child: Row(
          children: [
            Icon(AppIcons.linkSimple, size: 20, color: colors.accentText),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Link on your clipboard',
                    style: context.textTheme.labelMedium?.copyWith(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    _displayLink,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            FilledButton(
              onPressed: onOpen,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              ),
              child: const Text('Open'),
            ),
            IconButton(
              tooltip: 'Dismiss clipboard link',
              onPressed: onDismiss,
              icon: const Icon(AppIcons.close, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}
