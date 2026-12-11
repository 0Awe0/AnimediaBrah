import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/library_filter.dart';

/// Opens the library filter sheet and returns the chosen selection.
Future<LibrarySelection?> showLibraryFilterSheet(
  BuildContext context, {
  required LibrarySelection selection,
  required List<String> categories,
  required List<String> tags,
}) {
  final colors = context.colors;

  return showModalBottomSheet<LibrarySelection>(
    context: context,
    isScrollControlled: true,
    backgroundColor: colors.surface,
    showDragHandle: false,
    builder: (context) => _LibraryFilterSheet(
      initial: selection,
      categories: categories,
      tags: tags,
    ),
  );
}

class _LibraryFilterSheet extends StatefulWidget {
  const _LibraryFilterSheet({
    required this.initial,
    required this.categories,
    required this.tags,
  });

  final LibrarySelection initial;
  final List<String> categories;
  final List<String> tags;

  @override
  State<_LibraryFilterSheet> createState() => _LibraryFilterSheetState();
}

class _LibraryFilterSheetState extends State<_LibraryFilterSheet> {
  late LibrarySelection _selection = widget.initial;

  LibraryFilter get _filter => _selection.filter;

  void _updateFilter(LibraryFilter filter) {
    setState(() => _selection = _selection.copyWith(filter: filter));
  }

  void _toggleCategory(String category) {
    final next = {..._filter.categories};
    if (!next.remove(category)) {
      next.add(category);
    }
    _updateFilter(_filter.copyWith(categories: next));
  }

  void _toggleTag(String tag) {
    final next = {..._filter.tags};
    if (!next.remove(tag)) {
      next.add(tag);
    }
    _updateFilter(_filter.copyWith(tags: next));
  }

  void _clear() {
    setState(() {
      _selection = LibrarySelection(
        tab: _selection.tab,
        sort: LibrarySort.recentlyActive,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return SafeArea(
      top: false,
      child: FractionallySizedBox(
        heightFactor: 0.86,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.outline,
                    borderRadius: AppRadii.pillRadius,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filter library',
                      style: context.textTheme.headlineSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(AppIcons.close),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                  children: [
                    _Section(
                      title: 'Show',
                      children: [
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            FilterChip(
                              key: const Key('library-filter-downloaded'),
                              label: const Text('Downloaded only'),
                              selected: _filter.downloadedOnly,
                              onSelected: (value) => _updateFilter(
                                _filter.copyWith(downloadedOnly: value),
                              ),
                            ),
                            FilterChip(
                              key: const Key('library-filter-in-progress'),
                              label: const Text('In progress'),
                              selected: _filter.inProgressOnly,
                              onSelected: (value) => _updateFilter(
                                _filter.copyWith(inProgressOnly: value),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (widget.categories.isNotEmpty)
                      _Section(
                        title: 'Categories',
                        children: [
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              for (final category in widget.categories)
                                FilterChip(
                                  label: Text(category),
                                  selected: _filter.categories.contains(
                                    category,
                                  ),
                                  onSelected: (_) => _toggleCategory(category),
                                ),
                            ],
                          ),
                        ],
                      ),
                    if (widget.tags.isNotEmpty)
                      _Section(
                        title: 'Tags',
                        children: [
                          Wrap(
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              for (final tag in widget.tags)
                                FilterChip(
                                  label: Text(tag),
                                  selected: _filter.tags.contains(tag),
                                  onSelected: (_) => _toggleTag(tag),
                                ),
                            ],
                          ),
                        ],
                      ),
                    _Section(
                      title: 'Sort by',
                      children: [
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            for (final sort in LibrarySort.values)
                              ChoiceChip(
                                key: Key('library-sort-${sort.name}'),
                                label: Text(sort.label),
                                selected: _selection.sort == sort,
                                onSelected: (_) => setState(
                                  () => _selection = _selection.copyWith(
                                    sort: sort,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  TextButton(
                    key: const Key('library-filter-clear'),
                    onPressed:
                        _filter.isActive ||
                            _selection.sort != LibrarySort.recentlyActive
                        ? _clear
                        : null,
                    child: const Text('Clear all'),
                  ),
                  const Spacer(),
                  FilledButton(
                    key: const Key('library-filter-apply'),
                    onPressed: () => Navigator.of(context).pop(_selection),
                    child: const Text('Show titles'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: colors.surfaceMuted,
          borderRadius: AppRadii.cardRadius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: context.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            ...children,
          ],
        ),
      ),
    );
  }
}
