import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/web_links.dart';
import '../../../core/widgets/app_logo.dart';
import '../../library/domain/library_item.dart';
import '../../library/presentation/library_providers.dart';
import '../../library/presentation/widgets/library_card.dart';
import '../domain/search_results.dart';
import 'search_providers.dart';

/// Global search across saved titles and their chapters.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _controller;
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(searchQueryProvider));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(searchQueryProvider);
    final overview = ref.watch(libraryOverviewProvider);
    final results = ref.watch(searchResultsProvider);
    final sources = query.trim().isEmpty
        ? const <Uri, String>{}
        : addedSourceLinks(overview.asData?.value ?? const []);

    return Scaffold(
      appBar: AppBar(title: const Text('Search')),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xs,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: _searchField(context, query),
            ),
            if (sources.isNotEmpty)
              TextButton.icon(
                onPressed: () => _searchSource(sources, query.trim()),
                icon: const Icon(AppIcons.link),
                label: const Text('Search added sources online'),
              ),
            Expanded(
              child: query.trim().isEmpty
                  ? const _SearchTips()
                  : overview.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (error, stackTrace) => _SearchError(
                        onRetry: () {
                          ref
                            ..invalidate(libraryEntriesProvider)
                            ..invalidate(libraryChaptersProvider)
                            ..invalidate(libraryHistoryProvider);
                        },
                      ),
                      data: (_) => results.isEmpty
                          ? _NoResults(query: query)
                          : _SearchResultsView(results: results),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _searchSource(Map<Uri, String> sources, String query) async {
    _focus.unfocus();
    final selected = await showModalBottomSheet<Uri>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text('Choose a source', style: context.textTheme.titleLarge),
          const Text('Only the source you select receives your search.'),
          for (final source in sources.entries)
            ListTile(
              leading: const Icon(AppIcons.link),
              title: Text(source.value),
              subtitle: source.value == source.key.host
                  ? null
                  : Text(source.key.host),
              onTap: () => Navigator.pop(context, source.key),
            ),
        ],
      ),
    );
    if (mounted && selected != null) {
      context.push(browseLocationFor(selected), extra: query);
    }
  }

  Widget _searchField(BuildContext context, String query) {
    final colors = context.colors;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppRadii.pillRadius,
        border: Border.all(color: colors.outline.withValues(alpha: 0.35)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Icon(AppIcons.magnifyingGlass, size: 20, color: colors.primary),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: TextField(
              key: const Key('global-search-field'),
              controller: _controller,
              focusNode: _focus,
              autofocus: true,
              textInputAction: TextInputAction.search,
              style: context.textTheme.bodyMedium?.copyWith(
                color: colors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'Search titles, authors, tags, chapters',
                border: InputBorder.none,
                isDense: true,
                hintStyle: context.textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
              onChanged: (value) =>
                  ref.read(searchQueryProvider.notifier).update(value),
            ),
          ),
          if (query.isNotEmpty)
            IconButton(
              key: const Key('global-search-clear'),
              tooltip: 'Clear search',
              visualDensity: VisualDensity.compact,
              onPressed: () {
                _controller.clear();
                ref.read(searchQueryProvider.notifier).clear();
                _focus.requestFocus();
              },
              icon: Icon(AppIcons.close, size: 18, color: colors.textSecondary),
            ),
        ],
      ),
    );
  }
}

class _SearchResultsView extends StatelessWidget {
  const _SearchResultsView({required this.results});

  final SearchResults results;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.huge,
      ),
      children: [
        if (results.sources.isNotEmpty) ...[
          _SectionHeader(
            title: 'Added sources',
            count: results.sources.length,
            color: colors.secondary,
          ),
          for (final source in results.sources.entries)
            ListTile(
              leading: const Icon(AppIcons.link),
              title: Text(source.value),
              subtitle: source.value == source.key.host
                  ? null
                  : Text(source.key.host),
              onTap: () => context.push(browseLocationFor(source.key)),
            ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (results.titles.isNotEmpty) ...[
          _SectionHeader(
            title: 'Titles',
            count: results.titles.length,
            color: colors.primary,
          ),
          const SizedBox(height: AppSpacing.sm),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              mainAxisSpacing: AppSpacing.md,
              crossAxisSpacing: AppSpacing.sm,
              childAspectRatio:
                  0.58 /
                  (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1, 2),
            ),
            itemCount: results.titles.length,
            itemBuilder: (context, index) {
              final item = results.titles[index];
              return LibraryCard(
                key: Key('search-title-${item.id}'),
                item: item,
                onTap: () => _openTitle(context, item),
              );
            },
          ),
        ],
        if (results.chapters.isNotEmpty) ...[
          if (results.titles.isNotEmpty) const SizedBox(height: AppSpacing.xl),
          _SectionHeader(
            title: 'Chapters',
            count: results.chapters.length,
            color: colors.secondary,
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final match in results.chapters)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: _ChapterResultRow(match: match),
            ),
        ],
      ],
    );
  }

  void _openTitle(BuildContext context, LibraryItem item) {
    final chapter = item.resumeChapter;
    final chapterId = chapter?.id;
    if (chapterId == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('This title has no chapters yet.')),
        );
      return;
    }
    context.push('/read/$chapterId');
  }
}

class _ChapterResultRow extends StatelessWidget {
  const _ChapterResultRow({required this.match});

  final SearchChapterResult match;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final chapterId = match.chapter.id;

    return Material(
      key: ValueKey('search-chapter-${match.chapter.id}'),
      color: colors.surface,
      borderRadius: AppRadii.cardRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: chapterId == null
            ? null
            : () => context.push('/read/$chapterId'),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: colors.secondary.withValues(alpha: 0.14),
                  borderRadius: AppRadii.thumbRadius,
                ),
                child: Icon(
                  AppIcons.bookOpen,
                  size: 18,
                  color: colors.secondary,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      match.chapter.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      match.item.entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.textTheme.bodySmall?.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(AppIcons.caretRight, size: 16, color: colors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.count,
    required this.color,
  });

  final String title;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            title,
            style: context.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          '$count',
          style: context.textTheme.labelMedium?.copyWith(
            color: context.colors.textSecondary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _SearchTips extends StatelessWidget {
  const _SearchTips();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                AppIcons.magnifyingGlass,
                size: 34,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Search your library',
              style: context.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Find a title, author, tag, source, or chapter. Search saved '
              'items offline, or send your query to a source you added.',
              style: context.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(size: 68, pose: MascotPose.sleepy),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Nothing matched "$query"',
              style: context.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Try a shorter phrase, another spelling, or a tag you remember.',
              style: context.textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchError extends StatelessWidget {
  const _SearchError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.warningCircle, size: 44, color: context.colors.error),
            const SizedBox(height: AppSpacing.md),
            Text(
              "Search couldn't be opened",
              style: context.textTheme.titleMedium,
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
