import 'package:animediabrah_extractors/animediabrah_extractors.dart';

import '../entities/chapter.dart';
import '../entities/update_check_result.dart';
import '../repositories/library_repository.dart';
import 'chapter_drafts.dart';

/// Fetches every saved source page and records newly discovered chapters.
///
/// Checks are best-effort: a site that is slow, offline, or still unsupported
/// is reported as a failure while the rest of the library continues.
class UpdateCheckService {
  UpdateCheckService({
    required this.registry,
    required this.repository,
    this.includeAdult = false,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final ExtractorRegistry registry;
  final LibraryRepository repository;
  final bool includeAdult;
  final DateTime Function() _now;

  Future<UpdateCheckResult> checkAll() async {
    final entries = await repository.libraryOnce();
    final updates = <EntryUpdate>[];
    final failures = <UpdateCheckFailure>[];
    final checkedAt = _now();

    for (final entry in entries) {
      final id = entry.id;
      if (id == null || (entry.isAdult && !includeAdult)) {
        continue;
      }

      final uri = _webUri(entry.sourceUrl);
      if (uri == null) {
        failures.add(
          UpdateCheckFailure(
            entry: entry,
            message: 'This title has no web page to check.',
          ),
        );
        continue;
      }

      try {
        final page = await registry.extract(uri);
        final drafts = chapterDraftsFor(page, entry.type);

        // A page with no readable chapters should not erase a saved list.
        if (drafts.isEmpty) {
          await repository.recordUpdateCheck(
            id,
            checkedAt: checkedAt,
            newChapterCount: 0,
          );
          continue;
        }

        final existing = await repository.chaptersFor(id);
        final newChapters = _newChapters(existing, drafts);
        final pendingBefore = entry.newChapterCount;
        final badgeCount = newChapters.isEmpty
            ? pendingBefore
            : pendingBefore + newChapters.length;

        await repository.replaceChapters(id, drafts);
        await repository.recordUpdateCheck(
          id,
          checkedAt: checkedAt,
          newChapterCount: badgeCount,
        );

        if (newChapters.isNotEmpty) {
          updates.add(
            EntryUpdate(
              entry: entry,
              newChapterCount: newChapters.length,
              newChapterTitles: [
                for (final chapter in newChapters.take(3)) chapter.title,
              ],
            ),
          );
        }
      } on ExtractorException catch (error) {
        failures.add(UpdateCheckFailure(entry: entry, message: error.message));
      } catch (_) {
        failures.add(
          UpdateCheckFailure(
            entry: entry,
            message: 'The source page could not be read.',
          ),
        );
      }
    }

    return UpdateCheckResult(
      checkedAt: checkedAt,
      updates: updates,
      failures: failures,
    );
  }

  Uri? _webUri(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      return null;
    }
    return uri;
  }

  List<ChapterDraft> _newChapters(
    List<Chapter> existing,
    List<ChapterDraft> incoming,
  ) {
    return [
      for (final draft in incoming)
        if (!_isKnown(existing, draft)) draft,
    ];
  }

  bool _isKnown(List<Chapter> existing, ChapterDraft draft) {
    final url = draft.url;
    final number = draft.number;
    final title = draft.title.trim().toLowerCase();

    for (final chapter in existing) {
      if (url != null && chapter.url != null && chapter.url == url) {
        return true;
      }
      if (number != null &&
          chapter.number != null &&
          chapter.number == number) {
        return true;
      }
      if (chapter.title.trim().toLowerCase() == title) {
        return true;
      }
    }
    return false;
  }
}

/// Convenience for UI copy: the newest titles first.
List<String> newestUpdateTitles(UpdateCheckResult result) {
  final titles = <String>[];
  for (final update in result.updates) {
    for (final title in update.newChapterTitles) {
      titles.add('${update.entry.title} · $title');
    }
  }
  return titles;
}
