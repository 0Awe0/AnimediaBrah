import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/web_links.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../domain/entities/download_task.dart';
import '../../collections/presentation/widgets/collection_picker_sheet.dart';
import '../../downloads/presentation/download_providers.dart';
import '../../shell/presentation/app_shell.dart';
import '../domain/library_filter.dart';
import '../domain/library_item.dart';
import 'library_providers.dart';
import 'update_providers.dart';
import 'widgets/library_card.dart';
import 'widgets/library_filter_sheet.dart';
import 'widgets/library_tab_bar.dart';
import 'widgets/library_updates_sheet.dart';
import 'widgets/tracker_sheet.dart';

/// The user's saved titles, grouped by content type and narrowed with filters.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  LibrarySelection _selection = const LibrarySelection();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      unawaited(ref.read(updateCheckProvider.notifier).autoCheck());
    });
  }

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(libraryOverviewProvider);

    return Scaffold(
      backgroundColor: context.colors.background,
      body: SafeArea(
        bottom: false,
        child: overview.when(
          loading: () => const _LibraryLoading(),
          error: (error, stackTrace) => _LibraryError(onRetry: _reloadLibrary),
          data: (items) => _buildLibrary(context, items),
        ),
      ),
    );
  }

  Widget _buildLibrary(BuildContext context, List<LibraryItem> items) {
    final visible = selectLibraryItems(items, _selection);
    final categories = libraryCategories(items);
    final tags = libraryTags(items);
    final counts = {
      for (final tab in LibraryTab.values) tab: items.where(tab.matches).length,
    };
    final newChapters = items.fold(
      0,
      (total, item) => total + item.newChapterCount,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final side = width >= 1120 ? (width - 1080) / 2 : AppSpacing.lg;
        final bottomInset = MediaQuery.paddingOf(context).bottom + 110;

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                side,
                AppSpacing.md,
                side,
                AppSpacing.sm,
              ),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Library',
                            style: context.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _summaryLine(items.length, visible.length),
                            style: context.textTheme.bodySmall?.copyWith(
                              color: context.colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _UpdatesButton(count: newChapters, onPressed: _openUpdates),
                    const SizedBox(width: AppSpacing.xs),
                    _FilterButton(
                      activeCount: _selection.filter.activeCount,
                      onPressed: () => _openFilters(items, categories, tags),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: LibraryTabBar(
                selected: _selection.tab,
                counts: counts,
                sidePadding: side,
                onSelected: (tab) =>
                    setState(() => _selection = _selection.copyWith(tab: tab)),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(side, AppSpacing.xs, side, 0),
              sliver: SliverToBoxAdapter(
                child: _LibraryShortcutBar(
                  onSearch: () => context.push('/search'),
                  onHistory: () => context.push('/history'),
                  onCollections: () => context.push('/collections'),
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                side,
                AppSpacing.sm,
                side,
                AppSpacing.xs,
              ),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Icon(
                      AppIcons.listDashes,
                      size: 15,
                      color: context.colors.textSecondary,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        _selection.sort.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.labelMedium?.copyWith(
                          color: context.colors.textSecondary,
                        ),
                      ),
                    ),
                    if (_selection.filter.isActive)
                      TextButton.icon(
                        key: const Key('library-clear-filters'),
                        onPressed: _clearFilters,
                        icon: const Icon(AppIcons.close, size: 16),
                        label: const Text('Clear'),
                      ),
                  ],
                ),
              ),
            ),
            if (visible.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyLibrary(
                  hasItems: items.isNotEmpty,
                  onAction: items.isEmpty
                      ? () => context.go('/home')
                      : _clearFilters,
                ),
              )
            else
              SliverPadding(
                padding: EdgeInsets.fromLTRB(side, 0, side, bottomInset),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 210,
                    mainAxisSpacing: AppSpacing.md,
                    crossAxisSpacing: AppSpacing.sm,
                    childAspectRatio:
                        0.58 /
                        (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
                          1,
                          2,
                        ),
                  ),
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final item = visible[index];
                    return LibraryCard(
                      key: Key('library-card-${item.id}'),
                      item: item,
                      onTap:
                          MediaQuery.sizeOf(context).width >=
                              AppShell.sidebarBreakpoint
                          ? () => context.push('/title/${item.id}')
                          : () => _openItem(item),
                      onMenu: () => _openItemMenu(item),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }

  String _summaryLine(int total, int visible) {
    final count = total == 1 ? '1 title' : '$total titles';
    final filtering =
        _selection.filter.isActive || _selection.tab != LibraryTab.all;
    if (!filtering) {
      return count;
    }
    return '$count · $visible shown';
  }

  Future<void> _openFilters(
    List<LibraryItem> items,
    List<String> categories,
    List<String> tags,
  ) async {
    final result = await showLibraryFilterSheet(
      context,
      selection: _selection,
      categories: categories,
      tags: tags,
    );
    if (result != null && mounted) {
      setState(() => _selection = result.copyWith(tab: _selection.tab));
    }
  }

  Future<void> _openUpdates() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.colors.surface,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => const LibraryUpdatesSheet(),
    );
  }

  void _clearFilters() {
    setState(() {
      _selection = LibrarySelection(tab: _selection.tab);
    });
  }

  void _reloadLibrary() {
    ref.invalidate(libraryEntriesProvider);
    ref.invalidate(libraryChaptersProvider);
    ref.invalidate(libraryHistoryProvider);
  }

  void _openItem(LibraryItem item) {
    final chapter = item.resumeChapter;
    final chapterId = chapter?.id;
    if (chapterId == null) {
      _showMessage('This title has no chapters yet.');
      return;
    }

    final entryId = item.entry.id;
    if (entryId != null && item.hasUpdates) {
      unawaited(ref.read(libraryRepositoryProvider).markUpdatesSeen(entryId));
    }
    context.push('/read/$chapterId');
  }

  Future<void> _openItemMenu(LibraryItem item) async {
    final action = await showModalBottomSheet<_LibraryAction>(
      context: context,
      backgroundColor: context.colors.surface,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _LibraryActionSheet(item: item),
    );
    if (action == null || !mounted) {
      return;
    }

    switch (action) {
      case _LibraryAction.open:
        _openItem(item);
      case _LibraryAction.details:
        context.push('/title/${item.id}');
      case _LibraryAction.favorite:
        await _toggleFavorite(item);
      case _LibraryAction.adult:
        try {
          await ref
              .read(libraryRepositoryProvider)
              .setAdult(item.id, !item.entry.isAdult);
          if (mounted) {
            _showMessage(
              item.entry.isAdult
                  ? 'Adult label removed.'
                  : 'Title marked as adult.',
            );
          }
        } on Object {
          if (mounted) _showMessage('Could not update the title.');
        }
      case _LibraryAction.collections:
        await _openCollectionPicker(item);
      case _LibraryAction.track:
        await showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          isScrollControlled: true,
          builder: (_) => TrackerSheet(entry: item.entry),
        );
      case _LibraryAction.source:
        _openSource(item);
      case _LibraryAction.remove:
        await _removeItem(item);
    }
  }

  Future<void> _openCollectionPicker(LibraryItem item) async {
    if (item.entry.id == null) {
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.colors.surface,
      showDragHandle: true,
      builder: (context) => CollectionPickerSheet(
        libraryId: item.entry.id!,
        title: item.entry.title,
      ),
    );
  }

  Future<void> _toggleFavorite(LibraryItem item) async {
    final id = item.entry.id;
    if (id == null) {
      return;
    }
    final favorite = !item.isFavorite;
    await ref.read(libraryRepositoryProvider).setFavorite(id, favorite);
    if (mounted) {
      _showMessage(
        favorite
            ? 'Added "${item.entry.title}" to favorites'
            : 'Removed "${item.entry.title}" from favorites',
      );
    }
  }

  void _openSource(LibraryItem item) {
    final uri = normalizeWebUri(item.entry.sourceUrl);
    if (uri == null) {
      _showMessage("That source link can't be opened anymore.");
      return;
    }
    context.push(browseLocationFor(uri));
  }

  Future<void> _removeItem(LibraryItem item) async {
    final id = item.entry.id;
    if (id == null) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove title?'),
        content: Text(
          'This removes "${item.entry.title}" and its reading progress from '
          'your library.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    final downloads =
        ref.read(downloadsProvider).asData?.value ?? const <DownloadTask>[];
    final manager = ref.read(downloadManagerProvider);
    for (final task in downloads) {
      final downloadId = task.id;
      if (task.libraryId == id && downloadId != null) {
        await manager.remove(downloadId);
      }
    }

    await ref.read(libraryRepositoryProvider).deleteEntry(id);
    if (mounted) {
      _showMessage('Removed "${item.entry.title}" from your library');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

enum _LibraryAction {
  open,
  details,
  favorite,
  adult,
  collections,
  track,
  source,
  remove,
}

class _LibraryActionSheet extends StatelessWidget {
  const _LibraryActionSheet({required this.item});

  final LibraryItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final verb = item.entry.type.isVideo ? 'Watch' : 'Read';

    return SafeArea(
      top: false,
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.xs,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.entry.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.typeLabel} · ${item.chapterCountLabel}',
                  style: context.textTheme.bodySmall?.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          ListTile(
            leading: Icon(AppIcons.play, color: colors.primary),
            title: Text(
              item.isStarted && !item.isCompleted
                  ? 'Continue ${verb.toLowerCase()}ing'
                  : '$verb from the start',
            ),
            onTap: () => Navigator.of(context).pop(_LibraryAction.open),
          ),
          ListTile(
            leading: Icon(AppIcons.list, color: colors.textSecondary),
            title: const Text('Title details'),
            onTap: () => Navigator.of(context).pop(_LibraryAction.details),
          ),
          ListTile(
            leading: Icon(
              AppIcons.heart,
              color: item.isFavorite ? colors.primary : colors.textSecondary,
            ),
            title: Text(
              item.isFavorite ? 'Remove from favorites' : 'Add to favorites',
            ),
            onTap: () => Navigator.of(context).pop(_LibraryAction.favorite),
          ),
          ListTile(
            leading: Icon(AppIcons.folder, color: colors.textSecondary),
            title: const Text('Add to collections'),
            onTap: () => Navigator.of(context).pop(_LibraryAction.collections),
          ),
          ListTile(
            leading: Icon(AppIcons.star, color: colors.textSecondary),
            title: const Text('Track this title'),
            onTap: () => Navigator.of(context).pop(_LibraryAction.track),
          ),
          ListTile(
            leading: Icon(AppIcons.lock, color: colors.textSecondary),
            title: Text(
              item.entry.isAdult ? 'Remove adult label' : 'Mark as adult',
            ),
            onTap: () => Navigator.of(context).pop(_LibraryAction.adult),
          ),
          ListTile(
            leading: Icon(AppIcons.link, color: colors.textSecondary),
            title: const Text('Open source page'),
            onTap: () => Navigator.of(context).pop(_LibraryAction.source),
          ),
          ListTile(
            leading: Icon(AppIcons.trash, color: colors.error),
            title: Text(
              'Remove from library',
              style: TextStyle(color: colors.error),
            ),
            onTap: () => Navigator.of(context).pop(_LibraryAction.remove),
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ),
    );
  }
}

/// Pill shortcuts for search, history, and collection shelves.
class _LibraryShortcutBar extends StatelessWidget {
  const _LibraryShortcutBar({
    required this.onSearch,
    required this.onHistory,
    required this.onCollections,
  });

  final VoidCallback onSearch;
  final VoidCallback onHistory;
  final VoidCallback onCollections;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _ShortcutPill(
            key: const Key('library-shortcut-search'),
            icon: AppIcons.magnifyingGlass,
            label: 'Search',
            color: context.colors.primary,
            onTap: onSearch,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _ShortcutPill(
            key: const Key('library-shortcut-history'),
            icon: AppIcons.clock,
            label: 'History',
            color: context.colors.secondary,
            onTap: onHistory,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _ShortcutPill(
            key: const Key('library-shortcut-collections'),
            icon: AppIcons.folder,
            label: 'Shelves',
            color: context.colors.accentText,
            onTap: onCollections,
          ),
        ),
      ],
    );
  }
}

class _ShortcutPill extends StatelessWidget {
  const _ShortcutPill({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withValues(alpha: 0.12),
      borderRadius: AppRadii.pillRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 9,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpdatesButton extends StatelessWidget {
  const _UpdatesButton({required this.count, required this.onPressed});

  final int count;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton.filledTonal(
          key: const Key('library-updates-button'),
          tooltip: 'Library updates',
          onPressed: onPressed,
          icon: const Icon(AppIcons.bell),
        ),
        if (count > 0)
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: AppRadii.pillRadius,
              ),
              child: Text(
                '$count',
                style: context.textTheme.labelSmall?.copyWith(
                  color: colors.onPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.activeCount, required this.onPressed});

  final int activeCount;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton.filledTonal(
          key: const Key('library-filter-button'),
          tooltip: 'Filter and sort',
          onPressed: onPressed,
          icon: const Icon(AppIcons.slidersHorizontal),
        ),
        if (activeCount > 0)
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: colors.primary,
                borderRadius: AppRadii.pillRadius,
              ),
              child: Text(
                '$activeCount',
                style: context.textTheme.labelSmall?.copyWith(
                  color: colors.onPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.hasItems, required this.onAction});

  final bool hasItems;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final title = hasItems
        ? 'Nothing matches those filters'
        : 'Your library is cozy and quiet';
    final message = hasItems
        ? 'Try another tab or loosen the filters to find your title.'
        : 'Paste a link on Home to add your first story, comic, or episode.';

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xxl,
          AppSpacing.xl,
          AppSpacing.xxl,
          AppSpacing.xxl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 84, pose: MascotPose.sleepy),
            const SizedBox(height: AppSpacing.lg),
            Text(
              title,
              style: context.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              style: context.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: onAction,
              icon: Icon(
                hasItems ? AppIcons.arrowClockwise : AppIcons.linkSimple,
                size: 18,
              ),
              label: Text(hasItems ? 'Clear filters' : 'Paste a link'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LibraryLoading extends StatelessWidget {
  const _LibraryLoading();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppLogo(size: 64, pose: MascotPose.loading),
          const SizedBox(height: AppSpacing.lg),
          CircularProgressIndicator(color: context.colors.primary),
        ],
      ),
    );
  }
}

class _LibraryError extends StatelessWidget {
  const _LibraryError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 76, pose: MascotPose.sad),
            const SizedBox(height: AppSpacing.lg),
            Text(
              "Your library couldn't be opened",
              style: context.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'The shelves are still here. Give it another try.',
              style: context.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(AppIcons.arrowClockwise, size: 18),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
