import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _saving = false;

  Future<void> _save(Future<void> Function() change) async {
    setState(() => _saving = true);
    try {
      await change();
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save this setting.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _allowAdult(bool allow, ThemeController controller) async {
    if (allow) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text('Show adult titles?'),
          content: const Text(
            'Confirm you are an adult and want to see titles marked as adult '
            'in this profile.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('I am an adult'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    await _save(() => controller.setShowAdultContent(allow));
  }

  @override
  Widget build(BuildContext context) {
    final preferences = ref.watch(themePreferencesProvider);
    final controller = ref.read(themePreferencesProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              _heading('Appearance'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      title: const Text('Theme'),
                      subtitle: Text(preferences.mode.label),
                      onTap: _saving
                          ? null
                          : () async {
                              final mode = await _choose(
                                'Theme',
                                AppThemeMode.values,
                                preferences.mode,
                                (mode) => mode.label,
                              );
                              if (mode != null && mounted) {
                                await _save(() => controller.setMode(mode));
                              }
                            },
                    ),
                    ListTile(
                      title: const Text('Accent color'),
                      subtitle: Text(preferences.accent.label),
                      onTap: _saving
                          ? null
                          : () async {
                              final accent = await _choose(
                                'Accent color',
                                AppAccent.values,
                                preferences.accent,
                                (accent) => accent.label,
                              );
                              if (accent != null && mounted) {
                                await _save(() => controller.setAccent(accent));
                              }
                            },
                    ),
                  ],
                ),
              ),
              _heading('Accessibility'),
              Card(
                child: SwitchListTile(
                  title: const Text('Reduce motion'),
                  subtitle: const Text(
                    'Avoid sliding, bouncing, and page-turn animations.',
                  ),
                  value: preferences.reduceMotion,
                  onChanged: _saving
                      ? null
                      : (value) =>
                            _save(() => controller.setReduceMotion(value)),
                ),
              ),
              _heading('Privacy'),
              Card(
                child: SwitchListTile(
                  title: const Text('Show adult titles'),
                  subtitle: const Text(
                    'Titles marked as adult are hidden by default.',
                  ),
                  value: preferences.showAdultContent,
                  onChanged: _saving
                      ? null
                      : (value) => _allowAdult(value, controller),
                ),
              ),
              _heading('Library and app'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(AppIcons.folder),
                      title: const Text('Backup and library JSON'),
                      onTap: () => context.push('/library-files'),
                    ),
                    ListTile(
                      leading: const Icon(AppIcons.lock),
                      title: const Text('Privacy'),
                      onTap: () => context.push('/privacy'),
                    ),
                    ListTile(
                      leading: const Icon(AppIcons.info),
                      title: const Text('About'),
                      onTap: () => context.push('/about'),
                    ),
                    ListTile(
                      leading: const Icon(AppIcons.bookOpen),
                      title: const Text('Open-source licenses'),
                      onTap: () => context.push('/licenses'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(String title) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
    child: Semantics(
      header: true,
      child: Text(title, style: context.textTheme.titleMedium),
    ),
  );

  Future<T?> _choose<T>(
    String title,
    List<T> values,
    T selected,
    String Function(T) label,
  ) => showDialog<T>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(title),
      children: [
        for (final value in values)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, value),
            child: Semantics(
              selected: value == selected,
              child: Text(label(value)),
            ),
          ),
      ],
    ),
  );
}
