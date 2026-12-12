import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../domain/entities/chapter.dart';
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
      appBar: AppBar(title: Text(item?.entry.title ?? 'Title details')),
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
}

class _TitleSummary extends StatelessWidget {
  const _TitleSummary({required this.item, required this.onOpen});

  final LibraryItem item;
  final ValueChanged<Chapter> onOpen;

  @override
  Widget build(BuildContext context) {
    final resume = item.resumeChapter;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: SizedBox(
              width: 160,
              height: 250,
              child: LibraryCard(item: item),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (resume != null)
            FilledButton.icon(
              onPressed: () => onOpen(resume),
              icon: const Icon(AppIcons.play),
              label: Text(
                '${item.isStarted ? 'Continue' : 'Start'} · ${resume.title}',
              ),
            ),
          if (item.entry.description.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(item.entry.description),
          ],
        ],
      ),
    );
  }
}

class _ChapterList extends StatelessWidget {
  const _ChapterList({required this.item, required this.onOpen, this.header});

  final LibraryItem item;
  final ValueChanged<Chapter> onOpen;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final video = item.entry.type.isVideo;
    return CustomScrollView(
      slivers: [
        if (header != null) SliverToBoxAdapter(child: header),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Semantics(
              header: true,
              child: Text(
                video ? 'Episodes' : 'Chapters',
                style: context.textTheme.titleLarge,
              ),
            ),
          ),
        ),
        if (item.chapters.isEmpty)
          const SliverToBoxAdapter(
            child: ListTile(title: Text('No chapters or episodes yet.')),
          )
        else
          SliverList.builder(
            itemCount: item.chapters.length,
            itemBuilder: (context, index) {
              final chapter = item.chapters[index];
              return ListTile(
                leading: Icon(video ? AppIcons.playCircle : AppIcons.bookOpen),
                title: Text(chapter.title),
                subtitle: chapter.readAt == null
                    ? null
                    : const Text('Finished'),
                trailing: chapter.isDownloaded
                    ? const Tooltip(
                        message: 'Saved for offline',
                        child: Icon(AppIcons.download),
                      )
                    : null,
                onTap: () => onOpen(chapter),
              );
            },
          ),
      ],
    );
  }
}
