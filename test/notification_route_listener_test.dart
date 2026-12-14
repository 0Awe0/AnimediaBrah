import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:animediabrah/app/app.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/domain/services/notification_service.dart';
import 'package:animediabrah/features/home/presentation/home_preview.dart';
import 'package:animediabrah/features/library/presentation/library_providers.dart';
import 'package:animediabrah/features/library/presentation/library_screen.dart';
import 'package:animediabrah/features/library/presentation/update_providers.dart';

class _FakeNotifications implements NotificationService {
  _FakeNotifications({this.initial, Stream<String>? routes})
    : _routes = routes ?? const Stream<String>.empty();

  final String? initial;
  final Stream<String> _routes;

  @override
  Stream<String> get routes => _routes;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<String?> initialRoute() async => initial;

  @override
  Future<void> showLibraryUpdate({
    required int newChapterCount,
    required String body,
  }) async {}
}

void main() {
  testWidgets('a notification that launches the app opens the library', (
    tester,
  ) async {
    final service = _FakeNotifications(initial: '/library');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(service),
          homeFeedProvider.overrideWithValue(const AsyncData(HomeFeed.preview)),
          autoCheckOnLibraryOpenProvider.overrideWithValue(false),
          libraryEntriesProvider.overrideWith((ref) => Stream.value(const [])),
          libraryChaptersProvider.overrideWith((ref) => Stream.value(const [])),
          libraryHistoryProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        child: const AnimediaBrahApp(),
      ),
    );
    await tester.pump(AppMotion.splash);
    await tester.pumpAndSettle();

    expect(find.byType(LibraryScreen), findsOneWidget);
  });

  testWidgets('a notification tapped while running opens the library', (
    tester,
  ) async {
    final controller = StreamController<String>.broadcast();
    addTearDown(controller.close);
    final service = _FakeNotifications(routes: controller.stream);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationServiceProvider.overrideWithValue(service),
          homeFeedProvider.overrideWithValue(const AsyncData(HomeFeed.preview)),
          autoCheckOnLibraryOpenProvider.overrideWithValue(false),
          libraryEntriesProvider.overrideWith((ref) => Stream.value(const [])),
          libraryChaptersProvider.overrideWith((ref) => Stream.value(const [])),
          libraryHistoryProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        child: const AnimediaBrahApp(),
      ),
    );
    await tester.pump(AppMotion.splash);
    await tester.pumpAndSettle();

    expect(find.byType(LibraryScreen), findsNothing);

    controller.add('/library');
    await tester.pumpAndSettle();

    expect(find.byType(LibraryScreen), findsOneWidget);
  });
}
