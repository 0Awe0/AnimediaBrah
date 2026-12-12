import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../domain/entities/collection.dart';

/// Asks for a name and creates a new collection shelf.
///
/// Returns the new collection id, or null when the user cancels or the name is
/// already taken.
Future<int?> showCreateCollectionDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  final name = await showDialog<String>(
    context: context,
    builder: (dialogContext) => const _CreateCollectionDialog(),
  );

  if (name == null || !context.mounted) {
    return null;
  }

  try {
    final id = await ref.read(collectionRepositoryProvider).create(name);
    if (context.mounted) {
      _message(context, 'Created "$name".');
    }
    return id;
  } catch (_) {
    if (context.mounted) {
      _message(context, 'A shelf with that name already exists.');
    }
    return null;
  }
}

class _CreateCollectionDialog extends StatefulWidget {
  const _CreateCollectionDialog();

  @override
  State<_CreateCollectionDialog> createState() =>
      _CreateCollectionDialogState();
}

class _CreateCollectionDialogState extends State<_CreateCollectionDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    if (value.isEmpty) {
      setState(() => _errorText = 'Give your shelf a name');
      return;
    }
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New collection'),
      content: TextField(
        key: const Key('collection-name-field'),
        controller: _controller,
        autofocus: true,
        maxLength: 80,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          labelText: 'Name',
          hintText: 'Cozy reads',
          errorText: _errorText,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.of(context).pop();
          },
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('collection-create-confirm'),
          onPressed: _submit,
          child: const Text('Create'),
        ),
      ],
    );
  }
}

void _message(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Confirms and deletes a collection, reporting the result.
Future<bool> deleteCollectionWithConfirm(
  BuildContext context,
  WidgetRef ref,
  Collection collection,
) async {
  final id = collection.id;
  if (id == null) {
    return false;
  }

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Delete "${collection.name}"?'),
      content: const Text(
        'The shelf goes away. Your titles stay safe in the library.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Keep it'),
        ),
        FilledButton(
          key: const Key('collection-delete-confirm'),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) {
    return false;
  }

  try {
    await ref.read(collectionRepositoryProvider).delete(id);
    if (context.mounted) {
      _message(context, 'Deleted "${collection.name}".');
    }
    return true;
  } catch (_) {
    if (context.mounted) {
      _message(context, "Couldn't delete that collection.");
    }
    return false;
  }
}
