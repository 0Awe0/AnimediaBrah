import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;

class LocalProfile {
  const LocalProfile(this.id, this.name, {this.salt, this.verifier});

  static const main = LocalProfile('default', 'Main profile');
  static final _idPattern = RegExp(r'^(default|[a-f0-9]{32})$');
  static final _pinPattern = RegExp(r'^[0-9]{4,12}$');
  static final _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 150000,
    bits: 256,
  );

  final String id;
  final String name;
  final String? salt;
  final String? verifier;

  bool get protected => verifier != null;
  bool get isMain => id == main.id;

  static LocalProfile create(String name) {
    final id = _randomBytes(16)
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    return LocalProfile(id, name);
  }

  Directory directory(Directory root) =>
      isMain ? root : Directory(p.join(root.path, 'profiles', id));

  LocalProfile renamed(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Enter a name for the profile.');
    }
    return LocalProfile(id, trimmed, salt: salt, verifier: verifier);
  }

  Future<LocalProfile> withPin(String pin) async {
    if (pin.isEmpty) return LocalProfile(id, name);
    if (!_pinPattern.hasMatch(pin)) {
      throw const FormatException('Use 4 to 12 digits for your PIN.');
    }
    final salt = _randomBytes(24);
    final key = await _derive(pin, salt);
    return LocalProfile(
      id,
      name,
      salt: base64Encode(salt),
      verifier: base64Encode(key),
    );
  }

  Future<bool> accepts(String pin) async {
    final expected = verifier;
    if (expected == null) return true;
    if (!_pinPattern.hasMatch(pin)) return false;
    final key = await _derive(pin, base64Decode(salt!));
    return SecretKeyData(key) == SecretKeyData(base64Decode(expected));
  }

  static List<int> _randomBytes(int length) {
    final random = Random.secure();
    return List.generate(length, (_) => random.nextInt(256));
  }

  static Future<List<int>> _derive(String pin, List<int> salt) async {
    final key = await _kdf.deriveKey(
      secretKey: SecretKey(utf8.encode(pin)),
      nonce: salt,
    );
    return key.extractBytes();
  }

  factory LocalProfile.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final name = json['name'] as String;
    final salt = json['salt'] as String?;
    final verifier = json['verifier'] as String?;
    if (!_idPattern.hasMatch(id) ||
        name.trim().isEmpty ||
        (salt == null) != (verifier == null) ||
        (salt != null && base64Decode(salt).length != 24) ||
        (verifier != null && base64Decode(verifier).length != 32)) {
      throw const FormatException('Invalid profile.');
    }
    return LocalProfile(id, name, salt: salt, verifier: verifier);
  }

  Map<String, String> toJson() => {
    'id': id,
    'name': name,
    'salt': ?salt,
    'verifier': ?verifier,
  };
}

class ProfileStore {
  const ProfileStore(this.root);

  final Directory root;

  File get _file => File(p.join(root.path, 'profiles.json'));

  Future<List<LocalProfile>> load() async {
    final file = _file;
    if (!await file.exists()) return [LocalProfile.main];
    final records = (jsonDecode(await file.readAsString()) as List)
        .cast<Map<String, dynamic>>()
        .map(LocalProfile.fromJson)
        .toList();
    final ids = records.map((profile) => profile.id).toSet();
    if (!ids.contains(LocalProfile.main.id) || ids.length != records.length) {
      throw const FormatException('Invalid profile list.');
    }
    return records;
  }

  Future<void> save(List<LocalProfile> profiles) async {
    final temp = File('${_file.path}.tmp');
    await temp.writeAsString(
      jsonEncode(profiles.map((p) => p.toJson()).toList()),
      flush: true,
    );
    await temp.rename(_file.path);
  }
}

/// Whether the main profile is locked, in which case background workers must
/// leave its data alone until the user unlocks the app.
bool mainProfileProtected(Iterable<LocalProfile> profiles) =>
    profiles.any((profile) => profile.isMain && profile.protected);
