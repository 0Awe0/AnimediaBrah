import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import 'profile_gate.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _saving = false;

  Future<void> _changePin(ProfileActions actions, {bool remove = false}) async {
    setState(() => _saving = true);
    try {
      final pin = remove ? '' : await showProfilePinDialog(context);
      if (pin == null || !mounted) return;
      await actions.changePin(pin);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(remove ? 'PIN removed.' : 'PIN saved.')),
        );
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save the profile PIN.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _rename(ProfileActions actions) async {
    setState(() => _saving = true);
    try {
      final name = await showDialog<String>(
        context: context,
        builder: (_) => _RenameProfileDialog(initial: actions.profile.name),
      );
      if (name == null || !mounted) return;
      if (name.trim() == actions.profile.name) return;
      await actions.rename(name);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Profile renamed.')));
      }
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not rename the profile.')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final actions = ref.watch(profileActionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
            icon: const Icon(AppIcons.gear),
          ),
          IconButton(
            tooltip: 'Stats and streaks',
            onPressed: () => context.push('/stats'),
            icon: const Icon(AppIcons.flame),
          ),
          IconButton(
            tooltip: 'Library files',
            onPressed: () => context.push('/library-files'),
            icon: const Icon(AppIcons.folder),
          ),
        ],
      ),
      body: actions != null
          ? ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                ListTile(
                  leading: const AppLogo(size: 48),
                  title: Text(actions.profile.name),
                  subtitle: Text(
                    actions.profile.protected
                        ? 'PIN locked in app'
                        : 'Local profile',
                  ),
                ),
                ListTile(
                  key: const Key('profile-rename'),
                  leading: const Icon(AppIcons.user),
                  title: const Text('Rename profile'),
                  onTap: _saving ? null : () => _rename(actions),
                ),
                ListTile(
                  leading: const Icon(AppIcons.userCircle),
                  title: Text(
                    actions.profile.protected
                        ? 'Lock or switch profile'
                        : 'Switch profile',
                  ),
                  onTap: _saving ? null : actions.switchProfile,
                ),
                ListTile(
                  leading: const Icon(AppIcons.lock),
                  title: Text(
                    actions.profile.protected ? 'Change PIN' : 'Set PIN',
                  ),
                  subtitle: const Text(
                    'Locks the profile screen in the app only; data and '
                    'backups are not encrypted.',
                  ),
                  onTap: _saving ? null : () => _changePin(actions),
                ),
                if (actions.profile.protected)
                  ListTile(
                    leading: const Icon(AppIcons.close),
                    title: const Text('Remove PIN'),
                    onTap: _saving
                        ? null
                        : () => _changePin(actions, remove: true),
                  ),
                if (!actions.profile.isMain)
                  const ListTile(
                    subtitle: Text(
                      'Downloads for this profile run while it is open.',
                    ),
                  ),
              ],
            )
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xxl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const AppLogo(size: 76),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Your profile is warming up',
                      style: context.textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Stats and streaks will show up here',
                      style: context.textTheme.bodyMedium?.copyWith(
                        color: colors.textSecondary,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _RenameProfileDialog extends StatefulWidget {
  const _RenameProfileDialog({required this.initial});

  final String initial;

  @override
  State<_RenameProfileDialog> createState() => _RenameProfileDialogState();
}

class _RenameProfileDialogState extends State<_RenameProfileDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    if (value.isEmpty) {
      setState(() => _error = 'Enter a name.');
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Rename profile'),
    content: TextField(
      key: const Key('profile-rename-field'),
      autofocus: true,
      controller: _controller,
      maxLength: 48,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(labelText: 'Profile name', errorText: _error),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        key: const Key('profile-rename-save'),
        onPressed: _submit,
        child: const Text('Save'),
      ),
    ],
  );
}
