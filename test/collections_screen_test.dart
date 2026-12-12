import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:animediabrah/app/providers.dart';
import 'package:animediabrah/core/theme/app_theme.dart';
import 'package:animediabrah/domain/entities/collection.dart';
import 'package:animediabrah/domain/repositories/collection_repository.dart';
import 'package:animediabrah/features/collections/presentation/collections_screen.dart';

/// In-memory shelves so the widget test never touches the database.
class FakeCollectionRepository implements CollectionRepository {
  final StreamController<List<Collection>> _shelves =
      StreamController<List<Collection>>.broadcast();
  final StreamController<List<CollectionMembership>> _memberships =
      StreamController<List<CollectionMembership>>.broadcast();

  List<Collection> _items = const [];
  int _nextId = 1;

  @override
  Stream<List<Collection>> watchCollections() async* {
    yield _items;
    yield* _shelves.stream;
  }

  @override
  Future<List<Collection>> collectionsOnce() async => _items;

  @override
  Stream<List<CollectionMembership>> watchMemberships() => _memberships.stream;

  @override
  Future<int> create(String name) async {
    final id = _nextId++;
    _items = [
      ..._items,
      Collection(id: id, name: name.trim(), createdAt: DateTime(2026)),
    ];
    _shelves.add(_items);
    return id;
  }

  @override
  Future<void> delete(int id) async {
    _items = [
      for (final item in _items)
        if (item.id != id) item,
    ];
    _shelves.add(_items);
  }

  @override
  Future<void> addEntry(int collectionId, int libraryId) async {}

  @override
  Future<void> removeEntry(int collectionId, int libraryId) async {}
}

void main() {
  late FakeCollectionRepository collections;

  setUp(() {
    collections = FakeCollectionRepository();
  });

  Future<void> pumpCollections(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          collectionRepositoryProvider.overrideWithValue(collections),
        ],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const CollectionsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('starts empty and creates a shelf', (tester) async {
    await pumpCollections(tester);

    expect(find.text('No collections yet'), findsOneWidget);

    await tester.tap(find.byKey(const Key('collections-empty-create')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('collection-name-field')),
      'Cozy reads',
    );
    await tester.tap(find.byKey(const Key('collection-create-confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Cozy reads'), findsOneWidget);
    expect(find.text('0 titles'), findsOneWidget);
    expect((await collections.collectionsOnce()).single.name, 'Cozy reads');
  });

  testWidgets('deletes a shelf after confirmation', (tester) async {
    final id = await collections.create('Watchlist');
    await pumpCollections(tester);

    expect(find.byKey(Key('collection-card-$id')), findsOneWidget);

    await tester.tap(find.byKey(Key('collection-menu-$id')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('collection-delete-confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('No collections yet'), findsOneWidget);
    expect(await collections.collectionsOnce(), isEmpty);
  });
}
