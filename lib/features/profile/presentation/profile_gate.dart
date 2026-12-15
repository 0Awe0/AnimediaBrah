import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../../app/app.dart';
import '../../../app/providers.dart';
import '../../../core/constants/app_info.dart';
import '../../../core/storage/app_paths.dart';
import '../../../core/storage/profile_store.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/app_logo.dart';
import 'about_screen.dart';

typedef ProfileActions = ({
  LocalProfile profile,
  VoidCallback switchProfile,
  Future<void> Function(String) changePin,
  Future<void> Function(String) rename,
});

final profileActionsProvider = Provider<ProfileActions?>((ref) => null);

/// Mounts a fresh app scope each time a profile is opened. Locked profiles
/// never mount their router, database providers, or share listener.
class ProfileGate extends StatefulWidget {
  const ProfileGate({super.key});

  @override
  State<ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<ProfileGate> {
  ProfileStore? _store;
  List<LocalProfile> _profiles = [];
  LocalProfile? _active;
  Directory? _activeDirectory;
  File? _appearanceFile;
  ThemePreferences _appearance = const ThemePreferences();
  bool _busy = true;
  File? _pendingNotice;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final store = ProfileStore(await appDataDirectory());
      final profiles = await store.load();
      final notice = File(p.join(store.root.path, 'legal-notice-v1'));
      final accepted = await notice.exists();
      if (!mounted) return;
      setState(() {
        _store = store;
        _profiles = profiles;
        _pendingNotice = accepted ? null : notice;
        _error = null;
      });
      if (accepted) await _openSingleProfile();
      if (mounted) setState(() => _busy = false);
    } on Object {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Could not open local profiles.';
      });
    }
  }

  Future<void> _openSingleProfile() async {
    final only = _profiles.singleOrNull;
    if (only != null && !only.protected) await _activate(only);
  }

  Future<void> _acceptNotice(BuildContext context, File notice) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await notice.writeAsString('accepted', flush: true);
      if (mounted) {
        setState(() => _pendingNotice = null);
        await _openSingleProfile();
      }
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save your acknowledgement.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(BuildContext context, LocalProfile profile) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (profile.protected) {
        final pin = await showProfilePinDialog(context, unlock: true);
        if (pin == null) return;
        if (!await profile.accepts(pin)) {
          await Future<void>.delayed(const Duration(milliseconds: 700));
          if (mounted) setState(() => _error = 'That PIN did not match.');
          return;
        }
      }
      if (mounted) await _activate(profile);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create(BuildContext context) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final name = await showDialog<String>(
        context: context,
        builder: (_) => const _ProfileInputDialog(
          title: 'New profile',
          label: 'Profile name',
          maxLength: 48,
        ),
      );
      if (name == null || !mounted) return;
      final profile = LocalProfile.create(name);
      final updated = [..._profiles, profile];
      await _store!.save(updated);
      if (!mounted) return;
      setState(() {
        _profiles = updated;
        _error = null;
      });
      await _activate(profile);
    } on Object {
      if (mounted) setState(() => _error = 'Could not create the profile.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePin(String pin) async {
    final active = _active!;
    final profile = await active.withPin(pin);
    final updated = [
      for (final item in _profiles) item.id == active.id ? profile : item,
    ];
    await _store!.save(updated);
    if (mounted) {
      setState(() {
        _active = profile;
        _profiles = updated;
      });
    }
  }

  Future<void> _rename(String name) async {
    final active = _active!;
    final profile = active.renamed(name);
    final updated = [
      for (final item in _profiles) item.id == active.id ? profile : item,
    ];
    await _store!.save(updated);
    if (mounted) {
      setState(() {
        _active = profile;
        _profiles = updated;
      });
    }
  }

  Future<void> _activate(LocalProfile profile) async {
    final directory = profile.directory(_store!.root);
    final appearanceFile = File(p.join(directory.path, 'appearance.json'));
    final appearance = await ThemePreferences.load(appearanceFile);
    if (!mounted) return;
    setState(() {
      _active = profile;
      _activeDirectory = profile.isMain ? null : directory;
      _appearanceFile = appearanceFile;
      _appearance = appearance;
    });
  }

  @override
  Widget build(BuildContext context) {
    final active = _active;
    if (active != null) {
      return ProviderScope(
        key: ValueKey(active.id),
        overrides: [
          profileDirectoryProvider.overrideWithValue(_activeDirectory),
          initialThemePreferencesProvider.overrideWithValue(_appearance),
          themePreferencesFileProvider.overrideWithValue(_appearanceFile),
          profileActionsProvider.overrideWithValue((
            profile: active,
            switchProfile: () => setState(() => _active = null),
            changePin: _changePin,
            rename: _rename,
          )),
        ],
        child: const AnimediaBrahApp(),
      );
    }

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: Builder(
        builder: (context) {
          if (_pendingNotice case final notice?) {
            return AboutScreen(onAccept: () => _acceptNotice(context, notice));
          }
          return _chooser(context);
        },
      ),
    );
  }

  Widget _chooser(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choose a profile')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Column(
                children: [
                  const AppLogo(size: 76),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    AppInfo.name,
                    textAlign: TextAlign.center,
                    style: AppTypography.wordmark.copyWith(
                      color: context.colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    AppInfo.tagline,
                    textAlign: TextAlign.center,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_error case final error?) ...[
                Text(error, textAlign: TextAlign.center),
                const SizedBox(height: AppSpacing.sm),
              ],
              if (_busy) const LinearProgressIndicator(),
              for (final profile in _profiles)
                ListTile(
                  title: Text(profile.name),
                  leading: Icon(
                    profile.protected ? AppIcons.lock : AppIcons.userCircle,
                  ),
                  onTap: _busy ? null : () => _open(context, profile),
                ),
              if (_store != null)
                FilledButton.icon(
                  onPressed: _busy ? null : () => _create(context),
                  icon: const Icon(AppIcons.plus),
                  label: const Text('New profile'),
                )
              else if (!_busy)
                FilledButton(
                  onPressed: () {
                    setState(() => _busy = true);
                    _load();
                  },
                  child: const Text('Try again'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<String?> showProfilePinDialog(
  BuildContext context, {
  bool unlock = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ProfileInputDialog(
      title: unlock ? 'Unlock profile' : 'Set profile PIN',
      label: unlock ? 'PIN' : 'PIN (4 to 12 digits)',
      maxLength: 12,
      pin: true,
    ),
  );
}

class _ProfileInputDialog extends StatefulWidget {
  const _ProfileInputDialog({
    required this.title,
    required this.label,
    required this.maxLength,
    this.pin = false,
  });

  final String title;
  final String label;
  final int maxLength;
  final bool pin;

  @override
  State<_ProfileInputDialog> createState() => _ProfileInputDialogState();
}

class _ProfileInputDialogState extends State<_ProfileInputDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    if (value.isEmpty ||
        (widget.pin && !RegExp(r'^[0-9]{4,12}$').hasMatch(value))) {
      setState(
        () => _error = widget.pin ? 'Enter 4 to 12 digits.' : 'Enter a name.',
      );
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      autofocus: true,
      controller: _controller,
      obscureText: widget.pin,
      enableSuggestions: !widget.pin,
      autocorrect: !widget.pin,
      keyboardType: widget.pin ? TextInputType.number : TextInputType.name,
      maxLength: widget.maxLength,
      decoration: InputDecoration(labelText: widget.label, errorText: _error),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Continue')),
    ],
  );
}
