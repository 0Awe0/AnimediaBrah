import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/web_links.dart';
import '../../../../core/widgets/app_logo.dart';

/// Friendly dead end for reader and player failures.
class ReaderErrorScreen extends StatelessWidget {
  const ReaderErrorScreen({
    super.key,
    required this.message,
    required this.onRetry,
    this.onBack,
    this.sourceUrl,
    this.onOpenInBrave,
    this.title = "Couldn't open that chapter",
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback? onBack;

  /// Original chapter or page address, offered as a browser fallback.
  final Uri? sourceUrl;

  final ValueChanged<Uri>? onOpenInBrave;

  final String title;

  void _back(BuildContext context) {
    if (onBack != null) {
      onBack!();
      return;
    }
    if (Navigator.of(context).canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final sourceUrl = this.sourceUrl;
    final openInBrave = onOpenInBrave;
    final canOpenInBrowser =
        sourceUrl != null &&
        (sourceUrl.scheme == 'http' || sourceUrl.scheme == 'https') &&
        sourceUrl.host.isNotEmpty;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppLogo(size: 72, pose: MascotPose.sad),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: context.textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: context.textTheme.bodyMedium?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      TextButton.icon(
                        onPressed: () => _back(context),
                        icon: const Icon(AppIcons.arrowLeft, size: 18),
                        label: const Text('Go back'),
                      ),
                      FilledButton.icon(
                        onPressed: onRetry,
                        icon: const Icon(AppIcons.arrowClockwise, size: 18),
                        label: const Text('Try again'),
                      ),
                      if (canOpenInBrowser)
                        OutlinedButton.icon(
                          onPressed: openInBrave == null
                              ? () => context.push(browseLocationFor(sourceUrl))
                              : () => openInBrave(sourceUrl),
                          icon: const Icon(AppIcons.linkSimple, size: 18),
                          label: Text(
                            openInBrave == null
                                ? 'Open in browser'
                                : 'Open in Brave',
                          ),
                        ),
                    ],
                  ),
                  if (canOpenInBrowser && openInBrave == null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'If the site uses a player or script this app cannot read, '
                      'you can still open the page in the browser.',
                      textAlign: TextAlign.center,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
