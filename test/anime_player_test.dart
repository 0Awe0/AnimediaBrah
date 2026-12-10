import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/providers.dart';
import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/core/services/playback_controller.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/domain/entities/chapter.dart';
import 'package:animediabrah/domain/entities/chapter_content.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';
import 'package:animediabrah/domain/services/chapter_content_service.dart';
import 'package:animediabrah/features/player/presentation/anime_player_screen.dart';
import 'package:animediabrah/features/reader/presentation/reader_providers.dart';
import 'package:animediabrah_extractors/animediabrah_extractors.dart';

class _FakePlayback implements PlaybackController {
  _FakePlayback()
    : _snapshot = const PlaybackSnapshot(
        duration: Duration(minutes: 24),
        volume: 1,
      );

  final StreamController<PlaybackSnapshot> _states =
      StreamController<PlaybackSnapshot>.broadcast();
  PlaybackSnapshot _snapshot;

  Uri? openedUrl;
  Duration? lastSeek;
  double? lastRate;
  bool started = false;

  void _emit(PlaybackSnapshot next) {
    _snapshot = next;
    _states.add(next);
  }

  @override
  PlaybackSnapshot get snapshot => _snapshot;

  @override
  Stream<PlaybackSnapshot> get states => _states.stream;

  @override
  Future<void> open(Uri url, {Duration startAt = Duration.zero}) async {
    openedUrl = url;
    _emit(_snapshot.copyWith(position: startAt));
  }

  @override
  Future<void> play() async {
    started = true;
    _emit(_snapshot.copyWith(playing: true));
  }

  @override
  Future<void> pause() async {
    _emit(_snapshot.copyWith(playing: false));
  }

  @override
  Future<void> seek(Duration position) async {
    lastSeek = position;
    _emit(_snapshot.copyWith(position: position));
  }

  @override
  Future<void> setVolume(double volume) async {
    _emit(_snapshot.copyWith(volume: volume));
  }

  @override
  Future<void> setRate(double rate) async {
    lastRate = rate;
    _emit(_snapshot.copyWith(rate: rate));
  }

  @override
  Future<void> dispose() async {
    await _states.close();
  }
}

class _FakeVideoService extends ChapterContentService {
  _FakeVideoService({this.failure}) : super(registry: ExtractorRegistry());

  final String? failure;

  @override
  Future<VideoContent> loadVideo(Chapter chapter) async {
    final message = failure;
    if (message != null) {
      throw ChapterContentException(message);
    }
    return VideoContent(
      url: Uri.parse('https://cdn.example.com/episode.m3u8'),
      title: chapter.title,
      mimeType: 'application/x-mpegURL',
    );
  }
}

void main() {
  late AppDatabase db;
  late DriftLibraryRepository repository;
  late LibraryEntry entry;
  late List<Chapter> chapters;
  late _FakePlayback playback;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftLibraryRepository(db);
    playback = _FakePlayback();

    final id = await repository.saveEntry(
      const LibraryEntry(
        title: 'Lantern Library',
        type: ContentType.anime,
        sourceUrl: 'https://example.com/anime/lantern',
      ),
    );
    await repository.replaceChapters(id, const [
      ChapterDraft(
        title: 'Episode 1',
        number: '1',
        url: 'https://example.com/anime/lantern/1',
      ),
      ChapterDraft(
        title: 'Episode 2',
        number: '2',
        url: 'https://example.com/anime/lantern/2',
      ),
    ]);
    entry = (await repository.findEntry(id))!;
    chapters = await repository.chaptersFor(id);
  });

  tearDown(() async {
    await playback.dispose();
    await db.close();
  });

  Future<void> pumpPlayer(WidgetTester tester, {String? failure}) async {
    tester.view.physicalSize = const Size(420, 860);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          libraryRepositoryProvider.overrideWithValue(repository),
          chapterContentServiceProvider.overrideWithValue(
            _FakeVideoService(failure: failure),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: AnimePlayerScreen(
            session: ReaderSession(
              entry: entry,
              chapter: chapters.first,
              chapters: chapters,
            ),
            playback: playback,
            videoSurface: const ColoredBox(color: Colors.black),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('player shows video controls and the episode list', (
    tester,
  ) async {
    await pumpPlayer(tester);

    expect(
      playback.openedUrl,
      Uri.parse('https://cdn.example.com/episode.m3u8'),
    );
    expect(find.text('Lantern Library'), findsOneWidget);
    expect(find.textContaining('Episode 1'), findsWidgets);
    expect(find.text('Up next'), findsOneWidget);
    expect(find.byTooltip('More'), findsOneWidget);
    expect(find.byTooltip('Play'), findsWidgets);
    expect(find.text('+10s'), findsOneWidget);
    expect(find.text('−10s'), findsOneWidget);
  });

  testWidgets('play, pause, and ten-second seeks reach the engine', (
    tester,
  ) async {
    await pumpPlayer(tester);

    await tester.tap(find.byTooltip('Play').last);
    await tester.pump();
    expect(playback.started, isTrue);
    expect(find.byTooltip('Pause'), findsWidgets);

    await tester.tap(find.text('+10s'));
    await tester.pump();
    expect(playback.lastSeek, const Duration(seconds: 10));

    await tester.tap(find.text('−10s'));
    await tester.pump();
    expect(playback.lastSeek, Duration.zero);
  });

  testWidgets('speed chip changes playback rate', (tester) async {
    await pumpPlayer(tester);

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Playback speed'));
    await tester.pumpAndSettle();
    expect(find.text('Playback speed'), findsOneWidget);

    await tester.tap(find.text('1.5×'));
    await tester.pumpAndSettle();

    expect(playback.lastRate, 1.5);
  });

  testWidgets('loading failures show a friendly message', (tester) async {
    await pumpPlayer(tester, failure: 'The stream is resting.');

    expect(find.text("Couldn't open that episode"), findsOneWidget);
    expect(find.text('The stream is resting.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  test('formatPlaybackTime pads minutes and hours', () {
    expect(formatPlaybackTime(Duration.zero), '00:00');
    expect(formatPlaybackTime(const Duration(seconds: 65)), '01:05');
    expect(
      formatPlaybackTime(const Duration(hours: 1, minutes: 1, seconds: 5)),
      '1:01:05',
    );
  });
}
