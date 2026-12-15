import 'dart:io';

import 'package:animediabrah/core/storage/profile_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keeps the existing profile path and verifies persisted PINs', () async {
    final root = await Directory.systemTemp.createTemp('animedia_profiles');
    addTearDown(() => root.delete(recursive: true));
    final store = ProfileStore(root);
    final main = (await store.load()).single;
    final secondary = await LocalProfile.create('Personal').withPin('0123');
    await store.save([main, secondary]);

    final profiles = await store.load();
    expect(profiles.first.directory(root).path, root.path);
    final locked = profiles.last;
    expect(locked.directory(root).path, isNot(root.path));
    expect(locked.protected, isTrue);
    expect(await locked.accepts('0123'), isTrue);
    expect(await locked.accepts('0124'), isFalse);
    expect((await locked.withPin('')).protected, isFalse);
  });

  test('renaming keeps the id and PIN', () async {
    final original = await LocalProfile.create('Old name').withPin('0123');
    final renamed = original.renamed('  New name  ');

    expect(renamed.id, original.id);
    expect(renamed.name, 'New name');
    expect(renamed.salt, original.salt);
    expect(renamed.verifier, original.verifier);
    expect(await renamed.accepts('0123'), isTrue);
    expect(() => original.renamed('   '), throwsFormatException);
  });

  test('only locking the main profile pauses background work', () async {
    final main = LocalProfile.main;
    final lockedMain = await main.withPin('0123');
    final lockedOther = await LocalProfile.create('Other').withPin('0123');

    expect(mainProfileProtected([main, lockedOther]), isFalse);
    expect(mainProfileProtected([lockedMain, lockedOther]), isTrue);
  });
}
