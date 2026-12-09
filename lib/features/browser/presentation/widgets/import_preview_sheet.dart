import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/providers.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../domain/entities/content_type.dart';
import '../../../../domain/services/link_import_service.dart';

/// Bottom sheet that reads [url], shows what was detected, and saves it.
///
/// Pops with a [LinkImportResult] when the user confirms.
class ImportPreviewSheet extends ConsumerStatefulWidget {
  const ImportPreviewSheet({super.key, required this.url});

  final Uri url;

  @override
  ConsumerState<ImportPreviewSheet> createState() => _ImportPreviewSheetState();
}

class _ImportPreviewSheetState extends ConsumerState<ImportPreviewSheet> {
  LinkImportPreview? _preview;
  Object? _loadError;
  String? _saveError;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
      _saveError = null;
    });

    try {
      final preview = await ref
          .read(linkImportServiceProvider)
          .prepare(widget.url);
      if (!mounted) {
        return;
      }
      setState(() {
        _preview = preview;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loadError = error;
        _loading = false;
      });
    }
  }

  Future<void> _commit() async {
    final preview = _preview;
    if (preview == null || _saving) {
      return;
    }

    setState(() {
      _saving = true;
      _saveError = null;
    });

    try {
      final result = await ref.read(linkImportServiceProvider).commit(preview);
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(result);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _saving = false;
        _saveError =
            "Couldn't save this title. Check your storage and try again.";
      });
    }
  }

  String _errorMessage(Object? error) {
    if (error is LinkImportException) {
      return error.message;
    }
    return "Couldn't read that page. The site may have changed or blocked the "
        'request. Try the page in the browser, then add it again.';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.outline,
                    borderRadius: AppRadii.pillRadius,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _preview?.isUpdate == true
                          ? 'Update in library'
                          : 'Add to library',
                      style: context.textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(AppIcons.close),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              if (_loading) const _LoadingBody(),
              if (!_loading && _loadError != null)
                _ErrorBody(
                  message: _errorMessage(_loadError),
                  onRetry: _load,
                  onCancel: () => Navigator.of(context).maybePop(),
                ),
              if (!_loading && _loadError == null && _preview != null) ...[
                _PreviewBody(preview: _preview!),
                if (_saveError != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    _saveError!,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: colors.error,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).maybePop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _commit,
                        icon: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(AppIcons.plus, size: 18),
                        label: Text(
                          _preview!.isUpdate
                              ? 'Update library'
                              : 'Add to library',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadingBody extends StatelessWidget {
  const _LoadingBody();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
      child: Column(
        children: [
          SizedBox(
            width: 34,
            height: 34,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Reading the page…',
            style: context.textTheme.bodyMedium?.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({
    required this.message,
    required this.onRetry,
    required this.onCancel,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.md),
        Icon(AppIcons.warningCircle, size: 36, color: colors.error),
        const SizedBox(height: AppSpacing.sm),
        Text(
          message,
          textAlign: TextAlign.center,
          style: context.textTheme.bodyMedium?.copyWith(
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Row(
          children: [
            TextButton(onPressed: onCancel, child: const Text('Cancel')),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(AppIcons.arrowClockwise, size: 18),
                label: const Text('Try again'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PreviewBody extends StatelessWidget {
  const _PreviewBody({required this.preview});

  final LinkImportPreview preview;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final detection = preview.detection;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Cover(url: preview.coverUrl),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    preview.title,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      _TypeChip(type: preview.type),
                      if (preview.isUpdate)
                        Chip(
                          avatar: Icon(
                            AppIcons.check,
                            size: 14,
                            color: colors.textPrimary,
                          ),
                          label: const Text('In your library'),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    [
                      preview.siteName,
                      '${preview.chapterCount} '
                          '${preview.chapterCount == 1 ? 'chapter' : 'chapters'}',
                      if (preview.author != null) preview.author!,
                    ].join(' · '),
                    style: context.textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: colors.surfaceMuted,
            borderRadius: AppRadii.cardRadius,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(AppIcons.sparkle, size: 18, color: colors.accentText),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      detection.reason,
                      style: context.textTheme.bodyMedium?.copyWith(
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (detection.signals.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  detection.signals.take(3).join(' '),
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
              if (!detection.isConfident) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  "This page was ambiguous, so we picked the closest match. "
                  'You can change the type later.',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Only add pages you have the right to access. AnimediaBrah saves '
          'the link and chapter list, not the content itself.',
          style: context.textTheme.bodySmall?.copyWith(
            color: colors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.url});

  final Uri? url;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return ClipRRect(
      borderRadius: AppRadii.coverRadius,
      child: SizedBox(
        width: 92,
        height: 122,
        child: url == null
            ? _CoverFallback(color: colors.surfaceMuted)
            : Image.network(
                url.toString(),
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    _CoverFallback(color: colors.surfaceMuted),
                loadingBuilder: (context, child, progress) {
                  if (progress == null) {
                    return child;
                  }
                  return ColoredBox(
                    color: colors.surfaceMuted,
                    child: const Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: color,
      child: Icon(
        AppIcons.bookOpen,
        size: 30,
        color: context.colors.textSecondary,
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({required this.type});

  final ContentType type;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final icon = switch (type) {
      ContentType.manga => AppIcons.image,
      ContentType.novel => AppIcons.fileText,
      ContentType.anime => AppIcons.playCircle,
    };

    return Chip(
      avatar: Icon(icon, size: 14, color: colors.accentText),
      backgroundColor: colors.surfaceMuted,
      label: Text('Detected: ${type.label}'),
      visualDensity: VisualDensity.compact,
    );
  }
}
