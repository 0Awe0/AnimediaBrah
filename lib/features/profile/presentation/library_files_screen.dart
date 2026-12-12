import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/library_archive.dart';

class LibraryFilesScreen extends ConsumerStatefulWidget {
  const LibraryFilesScreen({super.key});

  @override
  ConsumerState<LibraryFilesScreen> createState() => _LibraryFilesScreenState();
}

class _LibraryFilesScreenState extends ConsumerState<LibraryFilesScreen> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Library files')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Text('Backup', style: context.textTheme.titleMedium),
          const Text(
            'Backups include titles, chapters, collections, history, and '
            'bookmarks. Offline media stays on this device.',
          ),
          _action('Save backup', AppIcons.download, backup: true, save: true),
          _action('Restore backup', AppIcons.upload, backup: true, save: false),
          const SizedBox(height: AppSpacing.lg),
          Text('Library JSON', style: context.textTheme.titleMedium),
          const Text(
            'Export or import titles, chapters, and collections. Imported items '
            'are merged into your library, keeping existing progress.',
          ),
          _action(
            'Export library',
            AppIcons.download,
            backup: false,
            save: true,
          ),
          _action(
            'Import library',
            AppIcons.upload,
            backup: false,
            save: false,
          ),
          if (_busy) const LinearProgressIndicator(),
        ],
      ),
    );
  }

  Widget _action(
    String label,
    IconData icon, {
    required bool backup,
    required bool save,
  }) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      enabled: !_busy,
      onTap: _busy ? null : () => _run(backup: backup, save: save),
    );
  }

  Future<void> _run({required bool backup, required bool save}) async {
    setState(() => _busy = true);
    final archive = LibraryArchive(ref.read(appDatabaseProvider));
    try {
      if (save) {
        final text = await archive.export(backup: backup);
        final date = DateTime.now().toIso8601String().split('T').first;
        final kind = backup ? 'backup' : 'library';
        final saved = await FilePicker.saveFile(
          fileName: 'animediabrah-$kind-$date.json',
          mimeType: 'application/json',
          bytes: Uint8List.fromList(utf8.encode(text)),
        );
        if (saved != null) _message('File saved.');
      } else {
        final files = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['json'],
        );
        if (files.isEmpty || !mounted) return;
        const maxBytes = 32 * 1024 * 1024;
        final buffer = BytesBuilder(copy: false);
        await for (final bytes in files.single.readAsByteStream()) {
          if (buffer.length + bytes.length > maxBytes) {
            throw const FormatException('File exceeds 32 MB.');
          }
          buffer.add(bytes);
        }
        if (!mounted) return;
        final count = await archive.import(
          utf8.decode(buffer.takeBytes()),
          backup: backup,
        );
        _message('Import complete. New titles: $count.');
      }
    } on FormatException {
      _message('The file is invalid, too large, or uses another format.');
    } on Object {
      _message(
        save ? 'Could not save the file.' : 'Could not import the file.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }
}
