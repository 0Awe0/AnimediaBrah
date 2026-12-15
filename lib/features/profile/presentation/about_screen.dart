import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_info.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_logo.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key, this.onAccept});

  final VoidCallback? onAccept;

  @override
  Widget build(BuildContext context) {
    final firstRun = onAccept != null;
    return Scaffold(
      appBar: AppBar(title: Text(firstRun ? 'Before you start' : 'About')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(AppSpacing.xxl),
            children: [
              const Center(child: AppLogo(glow: true)),
              const SizedBox(height: AppSpacing.lg),
              Text(
                firstRun ? 'Welcome to ${AppInfo.name}' : AppInfo.name,
                style: context.textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xs),
              const Text(
                'Version ${AppInfo.version}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              const Text(AppInfo.legalNotice, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  TextButton(
                    onPressed: () => context.push('/privacy'),
                    child: const Text('Privacy'),
                  ),
                  TextButton(
                    onPressed: () => context.push('/licenses'),
                    child: const Text('Open-source licenses'),
                  ),
                ],
              ),
              if (firstRun) ...[
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: onAccept,
                  child: const Text('I understand'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
