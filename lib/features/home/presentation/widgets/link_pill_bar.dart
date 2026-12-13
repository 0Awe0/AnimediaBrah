import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';

/// The pill-shaped link importer at the top of home.
class LinkPillBar extends StatefulWidget {
  const LinkPillBar({super.key, required this.onSubmit});

  final ValueChanged<String> onSubmit;

  @override
  State<LinkPillBar> createState() => _LinkPillBarState();
}

class _LinkPillBarState extends State<LinkPillBar> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) {
      return;
    }

    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      _showMessage('Your clipboard is empty');
      return;
    }

    _controller.text = text;
    _controller.selection = TextSelection.collapsed(offset: text.length);
    _focusNode.requestFocus();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    widget.onSubmit(_controller.text);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Material(
      color: colors.surface,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Row(
          children: [
            const SizedBox(width: AppSpacing.xs),
            IconButton(
              tooltip: 'Paste from clipboard',
              onPressed: _pasteFromClipboard,
              icon: Icon(AppIcons.linkSimple, color: colors.textSecondary),
            ),
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                textInputAction: TextInputAction.go,
                onSubmitted: (_) => _submit(),
                style: context.textTheme.bodyLarge,
                decoration: InputDecoration(
                  hintText: 'Paste a link',
                  filled: false,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.sm,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  hintStyle: context.textTheme.bodyLarge?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: FilledButton(
                onPressed: _submit,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(68, 46),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                ),
                child: const Text('Go'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
