import 'dart:math' as math;

import 'package:animediabrah_extractors/animediabrah_extractors.dart';

import '../entities/update_check_result.dart';
import '../repositories/library_repository.dart';
import 'chapter_drafts.dart';
import 'import_page_mode.dart';

/// Fetches every saved source page and records newly discovered chapters.
///
/// Checks are best-effort: a site that is slow, offline, or still unsupported
/// is reported as a failure while the rest of the library continues. Requests
/// to the same host are spaced out with a little jitter, and a 429/503
/// response pauses that host instead of hammering it.
class UpdateCheckService {
  UpdateCheckService({
    required this.registry,
    required this.repository,
    this.includeAdult = false,
    DateTime Function()? now,
    Future<void> Function(Duration)? wait,
    math.Random? random,
    this.hostDelay = const Duration(milliseconds: 1200),
    this.hostJitter = 0.5,
  }) : _now = now ?? DateTime.now,
       _wait = wait ?? ((duration) => Future<void>.delayed(duration)),
       _random = random ?? math.Random();

  final ExtractorRegistry registry;
  final LibraryRepository repository;
  final bool includeAdult;
  final DateTime Function() _now;
  final Future<void> Function(Duration) _wait;
  final math.Random _random;
  final Duration hostDelay;
  final double hostJitter;

  static const defaultRateLimitBackoff = Duration(minutes: 5);

  final Map<String, DateTime> _lastRequestByHost = {};
  final Map<String, DateTime> _blockedUntilByHost = {};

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

      final host = uri.host.toLowerCase();
      final blockedUntil = _blockedUntilByHost[host];
      if (blockedUntil != null) {
        if (_now().isBefore(blockedUntil)) {
          failures.add(
            UpdateCheckFailure(
              entry: entry,
              message:
                  'Skipped $host because the site asked us to slow down. '
                  'Try again later.',
            ),
          );
          continue;
        }
        _blockedUntilByHost.remove(host);
      }

      final last = _lastRequestByHost[host];
      if (last != null) {
        final delay = _delayForHost();
        final readyAt = last.add(delay);
        final now = _now();
        if (now.isBefore(readyAt)) {
          await _wait(readyAt.difference(now));
        }
      }
      _lastRequestByHost[host] = _now();

      try {
        final page = await registry.extract(uri);
        final drafts = chapterDraftsFor(
          page,
          entry.type,
          mode: ImportPageMode.series,
        );
        final newChapters = await repository.mergeChapters(id, drafts);
        await repository.recordUpdateCheck(
          id,
          checkedAt: checkedAt,
          newChapterCount: entry.newChapterCount + newChapters.length,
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
        if (error.isRateLimited) {
          final backoff = error.retryAfter ?? defaultRateLimitBackoff;
          _blockedUntilByHost[host] = _now().add(backoff);
        }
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

  Duration _delayForHost() {
    final jitter = hostJitter <= 0
        ? 0
        : (_random.nextDouble() * hostJitter * hostDelay.inMilliseconds)
              .round();
    return Duration(milliseconds: hostDelay.inMilliseconds + jitter);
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
