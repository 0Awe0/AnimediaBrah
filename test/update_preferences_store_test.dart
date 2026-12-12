import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:animediabrah/data/updates/json_update_preferences_store.dart';
import 'package:animediabrah/domain/entities/update_preferences.dart';

void main() {
  late Directory temp;
  late File file;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('animediabrah-updates-');
    file = File(p.join(temp.path, 'update_preferences.json'));
  });

  tearDown(() => temp.delete(recursive: true));

  test('missing preferences use privacy-friendly defaults', () async {
    final store = JsonUpdatePreferencesStore(file: file);
    final preferences = await store.load();

    expect(preferences.notificationsEnabled, isFalse);
    expect(preferences.autoCheck, isTrue);
  });

  test('saved preferences round-trip', () async {
    final store = JsonUpdatePreferencesStore(file: file);

    await store.save(
      const UpdatePreferences(notificationsEnabled: true, autoCheck: false),
    );
    final loaded = await store.load();

    expect(loaded.notificationsEnabled, isTrue);
    expect(loaded.autoCheck, isFalse);
  });

  test('corrupt preferences fall back to defaults', () async {
    await file.writeAsString('{not json');
    final store = JsonUpdatePreferencesStore(file: file);

    expect((await store.load()).autoCheck, isTrue);
    expect((await store.load()).notificationsEnabled, isFalse);
  });

  test('non-boolean values are ignored', () async {
    await file.writeAsString('{"notificationsEnabled":"yes","autoCheck":4}');
    final store = JsonUpdatePreferencesStore(file: file);
    final preferences = await store.load();

    expect(preferences.notificationsEnabled, isFalse);
    expect(preferences.autoCheck, isTrue);
  });
}
