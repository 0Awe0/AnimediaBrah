import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/providers.dart';
import 'package:animediabrah/core/database/app_database.dart';
import 'package:animediabrah/core/services/cast_service.dart';
import 'package:animediabrah/core/services/pip_service.dart';
import 'package:animediabrah/core/services/playback_controller.dart';
import 'package:animediabrah/core/storage/reader_settings_store.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/data/repositories/drift_library_repository.dart';
import 'package:animediabrah/domain/entities/chapter.dart';
import 'package:animediabrah/domain/entities/chapter_content.dart';
import 'package:animediabrah/domain/entities/content_type.dart';
import 'package:animediabrah/domain/entities/library_entry.dart';
import 'package:animediabrah/domain/services/chapter_content_service.dart';
import 'package:animediabrah/features/player/presentation/anime_player_screen.dart';
import 'package:animediabrah/features/reader/presentation/reader_providers.dart';
import 'package:animediabrah/features/reader/presentation/reader_settings.dart';
import 'package:animediabrah_extractors/animediabrah_extractors.dart';

class _MemorySettingsStore extends ReaderSettingsStore {
  ReaderSettings saved = const ReaderSettings();

  @override
  Future<ReaderSettings> load() async => saved;

  @override
  Future<void> save(ReaderSettings settings) async {
    saved = settings;
  }
}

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
  final List<Uri> openedUrls = [];
  Duration? lastSeek;
  double? lastRate;
  Uri? lastSubtitle;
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
    openedUrls.add(url);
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
  Future<void> setSubtitle(Uri? url) async {
    lastSubtitle = url;
  }

  void complete() {
    _emit(
      _snapshot.copyWith(
        position: _snapshot.duration,
        playing: false,
        completed: true,
      ),
    );
  }

  @override
  Future<void> dispose() async {
    await _states.close();
  }
}

class _FakeCast implements CastService {
  _FakeCast({this.supported = false, this.found = const []});

  final bool supported;
  final List<CastDeviceInfo> found;
  CastDeviceInfo? connectedTo;
  Uri? castUrl;
  bool discoveryStarted = false;
  bool discoveryStopped = false;
  bool stoppedCasting = false;

  @override
  bool get isSupported => supported;

  @override
  Stream<List<CastDeviceInfo>> get devices => Stream.value(found);

  @override
  Future<void> startDiscovery() async {
    discoveryStarted = true;
  }

  @override
  Future<void> stopDiscovery() async {
    discoveryStopped = true;
  }

  @override
  Future<void> connect(CastDeviceInfo device) async {
    connectedTo = device;
  }

  @override
  Future<void> cast(
    Uri url, {
    required String title,
    required String subtitle,
    String? contentType,
  }) async {
    castUrl = url;
  }

  @override
  Future<void> stopCasting() async {
    stoppedCasting = true;
  }
}

class _FakePip implements PipService {
  _FakePip({this.available = false});

  final bool available;
  bool entered = false;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> enter() async {
    entered = true;
    return available;
  }
}

class _FakeVideoService extends ChapterContentService {
  _FakeVideoService({
    this.failure,
    this.variants = const {},
    this.subtitleUrls = const [],
  }) : super(registry: ExtractorRegistry());

  final String? failure;
  final Map<String, Uri> variants;
  final List<Uri> subtitleUrls;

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
      variants: variants,
      subtitleUrls: subtitleUrls,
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

  Future<void> pumpPlayer(
    WidgetTester tester, {
    String? failure,
    Map<String, Uri> variants = const {},
    List<Uri> subtitleUrls = const [],
    double? resumeProgress,
    _FakePip? pip,
    _FakeCast? cast,
    _MemorySettingsStore? store,
  }) async {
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
            _FakeVideoService(
              failure: failure,
              variants: variants,
              subtitleUrls: subtitleUrls,
            ),
          ),
          pipServiceProvider.overrideWithValue(pip ?? _FakePip()),
          castServiceProvider.overrideWithValue(cast ?? _FakeCast()),
          readerSettingsStoreProvider.overrideWithValue(
            store ?? _MemorySettingsStore(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: AnimePlayerScreen(
            session: ReaderSession(
              entry: entry,
              chapter: chapters.first,
              chapters: chapters,
              resumeProgress: resumeProgress,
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

  testWidgets('fullscreen hides the list until Escape or Back', (tester) async {
    const channel = MethodChannel('animediabrah/player');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await pumpPlayer(tester);
    for (final escape in [true, false]) {
      await tester.tap(find.byTooltip('Fullscreen'));
      await tester.pump();
      expect(find.text('Up next'), findsNothing);
      expect(find.byTooltip('Exit fullscreen'), findsOneWidget);
      if (escape) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      } else {
        await tester.binding.handlePopRoute();
      }
      await tester.pump();
      expect(find.text('Up next'), findsOneWidget);
    }
  });

  testWidgets('episode list sorts newest first with true numbers and saves', (
    tester,
  ) async {
    await repository.setChaptersCompleted(entry.id!, {
      chapters.last.id!,
    }, completed: true);
    chapters = await repository.chaptersFor(entry.id!);
    final store = _MemorySettingsStore();
    await pumpPlayer(tester, store: store);

    final second = find.byKey(ValueKey('episode-row-${chapters.last.id}'));
    final first = find.byKey(ValueKey('episode-row-${chapters.first.id}'));
    expect(tester.getTopLeft(second).dy, lessThan(tester.getTopLeft(first).dy));
    expect(find.text('Episode 2'), findsNWidgets(2));
    expect(find.text('Now playing · episode 1'), findsOneWidget);

    final colors = AnimediaColors.dark();
    expect(tester.widget<Material>(second).color, colors.surfaceMuted);
    expect(tester.widget<Material>(first).color, colors.surfaceRaised);
    expect(find.text('Latest first'), findsOneWidget);

    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Episodes'));
    await tester.pumpAndSettle();

    Finder inSheet(Finder finder) =>
        find.descendant(of: find.byType(BottomSheet), matching: finder);

    expect(
      tester.getTopLeft(inSheet(second)).dy,
      lessThan(tester.getTopLeft(inSheet(first)).dy),
    );
    await tester.tap(inSheet(find.byTooltip('Sort episodes')));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(inSheet(first)).dy,
      lessThan(tester.getTopLeft(inSheet(second)).dy),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(store.saved.chapterOrder, ChapterOrder.oldestFirst);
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
    expect(find.text('Watch on website'), findsOneWidget);
  });

  testWidgets('quality sheet swaps streams and keeps the position', (
    tester,
  ) async {
    final hd = Uri.parse('https://cdn.example.com/episode-720.m3u8');
    await pumpPlayer(tester, variants: {'720p': hd});

    expect(find.text('Auto'), findsOneWidget);
    await tester.tap(find.text('Auto'));
    await tester.pumpAndSettle();
    expect(find.text('Quality'), findsOneWidget);

    await tester.tap(find.text('720p').last);
    await tester.pumpAndSettle();

    expect(playback.openedUrls.last, hd);
    expect(find.text('720p'), findsOneWidget);
  });

  testWidgets('subtitle sheet selects and clears tracks', (tester) async {
    final subs = Uri.parse('https://cdn.example.com/episode.vtt');
    await pumpPlayer(tester, subtitleUrls: [subs]);

    expect(find.text('Off'), findsOneWidget);
    await tester.tap(find.text('Off'));
    await tester.pumpAndSettle();
    expect(find.text('Subtitles'), findsOneWidget);

    await tester.tap(find.text('Subtitle 1'));
    await tester.pumpAndSettle();
    expect(playback.lastSubtitle, subs);
    expect(find.text('Subtitle 1'), findsOneWidget);
  });

  testWidgets('saved progress resumes at the same spot', (tester) async {
    await pumpPlayer(tester, resumeProgress: 0.5);

    expect(playback.lastSeek, const Duration(minutes: 12));
  });

  testWidgets('finished episodes offer the next one', (tester) async {
    await pumpPlayer(tester);

    playback.complete();
    await tester.pump();
    await tester.pump();

    expect(find.text('Playing in 5s'), findsOneWidget);
    await tester.tap(find.text('Stay here'));
    await tester.pump();
    expect(find.text('Playing in 5s'), findsNothing);
  });

  testWidgets('picture in picture is offered when available', (tester) async {
    final pip = _FakePip(available: true);
    await pumpPlayer(tester, pip: pip);

    await tester.tap(find.byTooltip('Picture in picture'));
    await tester.pump();

    expect(pip.entered, isTrue);
  });

  testWidgets('cast sheet finds a receiver and starts casting', (tester) async {
    final cast = _FakeCast(
      supported: true,
      found: const [CastDeviceInfo(id: 'tv-1', name: 'Living Room')],
    );
    await pumpPlayer(tester, cast: cast);

    await tester.tap(find.byTooltip('Cast'));
    await tester.pumpAndSettle();
    expect(cast.discoveryStarted, isTrue);
    expect(find.text('Living Room'), findsOneWidget);

    await tester.tap(find.text('Living Room'));
    await tester.pumpAndSettle();

    expect(cast.connectedTo?.name, 'Living Room');
    expect(cast.castUrl, Uri.parse('https://cdn.example.com/episode.m3u8'));
    expect(find.text('Casting to Living Room'), findsOneWidget);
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
