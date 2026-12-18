import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../domain/entities/chapter.dart';
import '../../../domain/entities/content_type.dart';
import '../../../domain/entities/download_task.dart';
import '../../downloads/presentation/download_providers.dart';
import '../../reader/presentation/reader_settings.dart';
import '../../reader/presentation/widgets/chapter_sort_button.dart';
import '../domain/library_item.dart';
import 'library_providers.dart';
import 'widgets/library_card.dart';

class LibraryDetailScreen extends ConsumerWidget {
  const LibraryDetailScreen({super.key, required this.libraryId});

  final int libraryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(libraryOverviewProvider);
    final item = overview.asData?.value
        .where((item) => item.id == libraryId)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          item?.entry.title ?? 'Title details',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (item != null)
            PopupMenuButton<_DetailAction>(
              tooltip: 'More actions',
              onSelected: (action) {
                if (action == _DetailAction.changeType) {
                  _changeType(context, ref, item);
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: _DetailAction.changeType,
                  child: Text('Change type'),
                ),
              ],
            ),
        ],
      ),
      body: overview.when(
        loading: () =>
            const Center(child: AppLogo(size: 76, pose: MascotPose.loading)),
        error: (error, stack) => Center(
          child: FilledButton(
            onPressed: () {
              ref.invalidate(libraryEntriesProvider);
              ref.invalidate(libraryChaptersProvider);
              ref.invalidate(libraryHistoryProvider);
            },
            child: const Text('Could not load title details. Try again'),
          ),
        ),
        data: (_) => item == null
            ? const Center(child: Text('This title is unavailable.'))
            : LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 720;
                  final cover = _TitleSummary(
                    item: item,
                    onOpen: (chapter) => _open(context, ref, item, chapter),
                  );
                  final chapters = _ChapterList(
                    item: item,
                    onOpen: (chapter) => _open(context, ref, item, chapter),
                    header: wide ? null : cover,
                  );
                  return wide
                      ? Row(
                          children: [
                            SizedBox(
                              width: 290,
                              child: ListView(children: [cover]),
                            ),
                            const VerticalDivider(width: 1),
                            Expanded(child: chapters),
                          ],
                        )
                      : chapters;
                },
              ),
      ),
    );
  }

  void _open(
    BuildContext context,
    WidgetRef ref,
    LibraryItem item,
    Chapter chapter,
  ) {
    final chapterId = chapter.id;
    if (chapterId == null) return;
    if (item.hasUpdates) {
      unawaited(ref.read(libraryRepositoryProvider).markUpdatesSeen(item.id));
    }
    context.push('/read/$chapterId');
  }

  Future<void> _changeType(
    BuildContext context,
    WidgetRef ref,
    LibraryItem item,
  ) async {
    final selected = await showDialog<ContentType>(
      context: context,
      builder: (context) =>
          _ChangeTypeDialog(title: item.entry.title, initial: item.entry.type),
    );
    if (!context.mounted || selected == null || selected == item.entry.type) {
      return;
    }

    String message;
    try {
      await ref
          .read(libraryRepositoryProvider)
          .updateEntryType(item.id, selected);
      message = 'Now using the ${selected.label.toLowerCase()} reader.';
    } catch (_) {
      message = "Couldn't change the content type. Try again.";
    }
    if (!context.mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

enum _DetailAction { changeType }

class _ChangeTypeDialog extends StatefulWidget {
  const _ChangeTypeDialog({required this.title, required this.initial});

  final String title;
  final ContentType initial;

  @override
  State<_ChangeTypeDialog> createState() => _ChangeTypeDialogState();
}

class _ChangeTypeDialogState extends State<_ChangeTypeDialog> {
  late ContentType _type = widget.initial;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return AlertDialog(
      scrollable: true,
      title: const Text('Change content type'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Choose the reader or player for "${widget.title}". Existing '
            'chapters keep their links.',
            style: context.textTheme.bodyMedium?.copyWith(
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final type in ContentType.values)
                ChoiceChip(
                  avatar: Icon(_typeIcon(type), size: 17),
                  label: Text(type.label),
                  selected: _type == type,
                  onSelected: (_) => setState(() => _type = type),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_type),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

IconData _typeIcon(ContentType type) {
  return switch (type) {
    ContentType.manga => AppIcons.image,
    ContentType.novel => AppIcons.bookOpen,
    ContentType.anime => AppIcons.playCircle,
  };
}

class _TitleSummary extends StatelessWidget {
  const _TitleSummary({required this.item, required this.onOpen});

  final LibraryItem item;
  final ValueChanged<Chapter> onOpen;

  @override
  Widget build(BuildContext context) {
    final resume = item.resumeChapter;
    final video = item.entry.type.isVideo;
    final textScale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
      1.0,
      2.0,
    );
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: SizedBox(
              width: 160,
              height: 250 + (textScale - 1) * 120,
              child: LibraryCard(item: item),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (resume != null) ...[
            FilledButton(
              onPressed: () => onOpen(resume),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(AppIcons.play, size: 20),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      item.hasProgress
                          ? video
                                ? 'Continue watching'
                                : 'Continue reading'
                          : video
                          ? 'Watch from the start'
                          : 'Read from the start',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              resume.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: context.textTheme.bodySmall?.copyWith(
                color: context.colors.textSecondary,
              ),
            ),
          ],
          if (item.entry.description.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(item.entry.description),
          ],
        ],
      ),
    );
  }
}

enum _ChapterAction { download, finish, reset }

class _ChapterList extends ConsumerStatefulWidget {
  const _ChapterList({required this.item, required this.onOpen, this.header});

  final LibraryItem item;
  final ValueChanged<Chapter> onOpen;
  final Widget? header;

  @override
  ConsumerState<_ChapterList> createState() => _ChapterListState();
}

class _ChapterListState extends ConsumerState<_ChapterList> {
  final _selectedIds = <int>{};
  bool _selecting = false;
  bool _busy = false;
  String? _message;

  void _toggle(int id) => setState(() {
    _selecting = true;
    _message = null;
    if (!_selectedIds.add(id)) _selectedIds.remove(id);
  });

  void _clearSelection() {
    _selectedIds.clear();
    _selecting = false;
  }

  String _markLabel(_ChapterAction action) {
    final video = widget.item.entry.type.isVideo;
    return switch (action) {
      _ChapterAction.download => 'Download',
      _ChapterAction.finish => video ? 'Mark as watched' : 'Mark as read',
      _ChapterAction.reset => video ? 'Mark as unwatched' : 'Mark as unread',
    };
  }

  Future<void> _apply(_ChapterAction action, List<Chapter> chapters) async {
    if (_busy || chapters.isEmpty) return;
    final entry = widget.item.entry;
    setState(() {
      _busy = true;
      _message = null;
    });
    String message;
    var clearSelection = true;
    try {
      if (action == _ChapterAction.download) {
        final manager = ref.read(downloadManagerProvider);
        var queued = 0;
        var failed = 0;
        var alreadySaved = 0;
        String? firstError;
        for (final chapter in chapters) {
          if (chapter.isDownloaded) {
            alreadySaved++;
            continue;
          }
          try {
            final task = await manager.enqueue(entry: entry, chapter: chapter);
            if (task.status == DownloadStatus.completed) {
              alreadySaved++;
            } else {
              queued++;
            }
          } on DownloadException catch (error) {
            firstError ??= error.message;
            failed++;
          } catch (_) {
            failed++;
          }
        }
        clearSelection = failed == 0;
        message = queued == 0 && failed > 0
            ? firstError ?? "Couldn't queue the selected downloads."
            : [
                if (queued > 0) '$queued in the download queue.',
                if (alreadySaved > 0) '$alreadySaved already saved offline.',
                if (failed > 0) '$failed could not be queued.',
              ].join(' ');
      } else {
        final completed = action == _ChapterAction.finish;
        await ref
            .read(libraryRepositoryProvider)
            .setChaptersCompleted(
              widget.item.id,
              chapters.map((chapter) => chapter.id).nonNulls.toSet(),
              completed: completed,
            );
        final label = _markLabel(action).replaceFirst('Mark as ', '');
        message = 'Marked ${chapters.length} as $label.';
      }
    } catch (_) {
      clearSelection = false;
      message = "Couldn't update the selected chapters. Try again.";
    }

    if (!mounted) return;
    setState(() {
      _busy = false;
      if (clearSelection) _clearSelection();
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final colors = context.colors;
    final video = item.entry.type.isVideo;
    final order = ref.watch(
      readerSettingsProvider.select((settings) => settings.chapterOrder),
    );
    final indices = order.displayIndices(item.chapters.length);
    final selected = [
      for (final chapter in item.chapters)
        if (_selectedIds.contains(chapter.id)) chapter,
    ];
    final list = CustomScrollView(
      slivers: [
        if (widget.header != null) SliverToBoxAdapter(child: widget.header),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Wrap(
              spacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    video ? 'Episodes' : 'Chapters',
                    style: context.textTheme.titleLarge,
                  ),
                ),
                if (item.chapters.isNotEmpty)
                  ChapterSortButton(
                    tooltip: video ? 'Sort episodes' : 'Sort chapters',
                  ),
                if (item.chapters.isNotEmpty)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            if (_selecting) {
                              _clearSelection();
                            } else {
                              _selecting = true;
                              _message = null;
                            }
                          }),
                    child: Text(_selecting ? 'Done' : 'Select'),
                  ),
                if (_selecting)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                            _selectedIds.addAll(
                              item.chapters
                                  .map((chapter) => chapter.id)
                                  .nonNulls,
                            );
                          }),
                    child: const Text('Select all'),
                  ),
              ],
            ),
          ),
        ),
        if (item.chapters.isEmpty)
          const SliverToBoxAdapter(
            child: ListTile(title: Text('No chapters or episodes yet.')),
          )
        else
          SliverList.builder(
            itemCount: indices.length,
            itemBuilder: (context, index) {
              final chapter = item.chapters[indices[index]];
              final id = chapter.id;
              final selected = _selectedIds.contains(id);
              final read = chapter.readAt != null;
              final markAction = read
                  ? _ChapterAction.reset
                  : _ChapterAction.finish;
              return ListTile(
                key: ValueKey('library-chapter-$id'),
                shape: const RoundedRectangleBorder(),
                selected: selected,
                tileColor: read ? colors.surfaceMuted : null,
                selectedTileColor: colors.primary.withValues(alpha: 0.16),
                leading: Icon(
                  read
                      ? AppIcons.checkCircle
                      : video
                      ? AppIcons.playCircle
                      : AppIcons.bookOpen,
                  color: selected
                      ? colors.accentText
                      : read
                      ? colors.success
                      : colors.textSecondary,
                ),
                title: Text(
                  chapter.title,
                  style: context.textTheme.bodyLarge?.copyWith(
                    color: selected
                        ? colors.accentText
                        : read
                        ? colors.textMuted
                        : colors.textPrimary,
                    fontWeight: selected ? FontWeight.w700 : null,
                  ),
                ),
                subtitle: read || chapter.isDownloaded
                    ? Text(
                        [
                          if (read) video ? 'Watched' : 'Read',
                          if (chapter.isDownloaded) 'Saved offline',
                        ].join(' · '),
                      )
                    : null,
                subtitleTextStyle: context.textTheme.bodySmall?.copyWith(
                  color: read ? colors.textMuted : colors.textSecondary,
                ),
                trailing: _selecting
                    ? Checkbox(
                        value: selected,
                        semanticLabel: 'Select ${chapter.title}',
                        onChanged: _busy || id == null
                            ? null
                            : (_) => _toggle(id),
                      )
                    : PopupMenuButton<_ChapterAction>(
                        tooltip: 'Actions for ${chapter.title}',
                        enabled: !_busy && id != null,
                        onSelected: (action) => _apply(action, [chapter]),
                        itemBuilder: (context) => [
                          if (!chapter.isDownloaded)
                            const PopupMenuItem(
                              value: _ChapterAction.download,
                              child: Text('Download'),
                            ),
                          PopupMenuItem(
                            value: markAction,
                            child: Text(_markLabel(markAction)),
                          ),
                        ],
                      ),
                onTap: _busy || id == null
                    ? null
                    : _selecting
                    ? () => _toggle(id)
                    : () => widget.onOpen(chapter),
                onLongPress: _busy || id == null ? null : () => _toggle(id),
              );
            },
          ),
      ],
    );
    return Column(
      children: [
        Expanded(child: list),
        if (_selecting || _message != null) ...[
          const Divider(height: 1),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.all(AppSpacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_message case final message?)
                  Row(
                    children: [
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(message),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Dismiss chapter update',
                        onPressed: () => setState(() => _message = null),
                        icon: const Icon(AppIcons.close),
                      ),
                    ],
                  ),
                if (_selecting)
                  Wrap(
                    spacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('${selected.length} selected'),
                      FilledButton.icon(
                        onPressed: _busy || selected.isEmpty
                            ? null
                            : () => _apply(_ChapterAction.download, selected),
                        icon: const Icon(AppIcons.download),
                        label: const Text('Download'),
                      ),
                      PopupMenuButton<_ChapterAction>(
                        tooltip: 'Mark selected',
                        enabled: !_busy && selected.isNotEmpty,
                        onSelected: (action) => _apply(action, selected),
                        itemBuilder: (context) => [
                          for (final action in [
                            _ChapterAction.finish,
                            _ChapterAction.reset,
                          ])
                            PopupMenuItem(
                              value: action,
                              child: Text(_markLabel(action)),
                            ),
                        ],
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.sm),
                          child: Text(
                            'Mark',
                            style: context.textTheme.labelLarge?.copyWith(
                              color: _busy || selected.isEmpty
                                  ? context.colors.textSecondary
                                  : context.colors.accentText,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
