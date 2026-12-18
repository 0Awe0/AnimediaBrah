import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/services/link_import_service.dart';
import '../../player/presentation/episode_web_player.dart';
import 'browser_providers.dart';
import 'widgets/import_preview_sheet.dart';

final episodeWebPlayerAvailableProvider = Provider<bool>(
  (ref) => EpisodeWebPlayer.isAvailable,
);

/// Opens user-selected links in Brave and offers a separate HTTP import.
class BrowserScreen extends ConsumerStatefulWidget {
  const BrowserScreen({
    super.key,
    this.initialUrl,
    this.sourceQuery,
    this.forPlayback = false,
  });

  final Uri? initialUrl;
  final String? sourceQuery;
  final bool forPlayback;

  @override
  ConsumerState<BrowserScreen> createState() => _BrowserScreenState();
}

class _BrowserScreenState extends ConsumerState<BrowserScreen> {
  bool _opening = false;
  bool _launchFailed = false;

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
    final titleId = result.entry.id;
    final added = result.addedChapterCount;
    final String message;
    if (!result.updated) {
      message = 'Added "${result.entry.title}" to your library';
    } else if (added > 0) {
      message =
          'Updated "${result.entry.title}" · '
          '+$added ${added == 1 ? 'chapter' : 'chapters'}';
    } else {
      message = 'Updated "${result.entry.title}" · no new chapters';
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: titleId == null
            ? null
            : SnackBarAction(
                label: 'View title',
                onPressed: () => context.push('/title/$titleId'),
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
      appBar: AppBar(
        title: Text(widget.forPlayback ? 'Watch on website' : 'Link options'),
      ),
      body: SafeArea(
        top: false,
        child: Center(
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
                    Text(uri.host, style: context.textTheme.titleMedium),
                    const SizedBox(height: AppSpacing.md),
                    if (ref.watch(episodeWebPlayerAvailableProvider) &&
                        uri.userInfo.isEmpty &&
                        (widget.forPlayback || _isEpisodeLink(uri))) ...[
                      FilledButton.icon(
                        onPressed: () => Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => EpisodeWebPlayer(url: uri),
                          ),
                        ),
                        icon: const Icon(AppIcons.play),
                        label: const Text('Watch in app'),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                    ],
                    OutlinedButton.icon(
                      onPressed: _opening ? null : _open,
                      icon: const Icon(AppIcons.link),
                      label: Text(_opening ? 'Opening…' : 'Open in Brave'),
                    ),
                    if (_launchFailed)
                      const Text(
                        'Could not open Brave. Install Brave and try again, '
                        'or copy the address above into your browser.',
                      ),
                    if (!widget.forPlayback) ...[
                      const SizedBox(height: AppSpacing.xs),
                      OutlinedButton(
                        onPressed: _addToLibrary,
                        child: const Text('Add this link to library'),
                      ),
                      const Text(
                        'Import reads the public page without running scripts. '
                        'Use the series link to find chapter or episode links.',
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    SelectableText(uri.toString()),
                    if (query != null && query.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(query),
                      TextButton(
                        onPressed: () =>
                            Clipboard.setData(ClipboardData(text: query)),
                        child: const Text('Copy search'),
                      ),
                    ],
                  ],
                  TextButton(onPressed: _close, child: const Text('Go back')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

bool _isEpisodeLink(Uri uri) {
  return uri.pathSegments.any(
        (part) =>
            const {'watch', 'episode', 'episodes'}.contains(part.toLowerCase()),
      ) ||
      uri.queryParameters.keys.any(
        (key) => const {'ep', 'episode'}.contains(key.toLowerCase()),
      );
}
