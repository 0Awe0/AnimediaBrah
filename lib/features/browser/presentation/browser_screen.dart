import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/services/link_import_service.dart';
import 'browser_providers.dart';
import 'widgets/import_preview_sheet.dart';

/// Opens user-selected links in Brave and offers a separate HTTP import.
class BrowserScreen extends ConsumerStatefulWidget {
  const BrowserScreen({
    super.key,
    this.initialUrl,
    this.sourceQuery,
    this.openOnArrival = true,
  });

  final Uri? initialUrl;
  final String? sourceQuery;
  final bool openOnArrival;

  @override
  ConsumerState<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends ConsumerState<BrowserScreen> {
  bool _opening = false;
  bool _launchFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.openOnArrival && widget.initialUrl != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) _open();
      });
    }
  }

  Future<void> _open() async {
    if (_opening) return;
    setState(() {
      _opening = true;
      _launchFailed = false;
    });
    final opened = await ref.read(openBraveProvider)(widget.initialUrl!);
    if (!mounted) return;
    setState(() {
      _opening = false;
      _launchFailed = !opened;
    });
  }

  Future<void> _addToLibrary() async {
    final result = await showModalBottomSheet<LinkImportResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => ImportPreviewSheet(url: widget.initialUrl!),
    );
    if (!mounted || result == null) return;
    final chapterId = result.firstChapterId;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.updated
              ? 'Updated "${result.entry.title}"'
              : 'Added "${result.entry.title}" to your library',
        ),
        action: chapterId == null
            ? null
            : SnackBarAction(
                label: 'Open',
                onPressed: () => context.push('/read/$chapterId'),
              ),
      ),
    );
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final uri = widget.initialUrl;
    final query = widget.sourceQuery;
    return Scaffold(
      appBar: AppBar(title: const Text('Web link')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: SizedBox(
            width: 460,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (uri == null)
                  Text(
                    "That link doesn't look right",
                    style: context.textTheme.titleLarge,
                  )
                else ...[
                  SelectableText(uri.toString()),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: _opening ? null : _open,
                    icon: const Icon(AppIcons.link),
                    label: Text(_opening ? 'Opening…' : 'Open in Brave'),
                  ),
                  if (_launchFailed)
                    const Text(
                      'Could not open Brave. Install Brave and try again, '
                      'or copy the address above into your browser.',
                    ),
                  if (query != null && query.isNotEmpty)
                    TextButton(
                      onPressed: () =>
                          Clipboard.setData(ClipboardData(text: query)),
                      child: Text('Copy search: $query'),
                    ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton(
                    onPressed: _addToLibrary,
                    child: const Text('Add this link to library'),
                  ),
                  const Text(
                    'Import reads the public page without running scripts. '
                    'Use the series link to find chapter or episode links.',
                  ),
                ],
                TextButton(onPressed: _close, child: const Text('Go back')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
