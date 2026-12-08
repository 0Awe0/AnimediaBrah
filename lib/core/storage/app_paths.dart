import 'dart:io';

import 'package:path/path.dart' as p;

/// Where the app keeps its persistent files.
///
/// Resolved without a platform plugin so the app builds with no native plugin
/// registration. On Android, the engine points [Directory.systemTemp] at the
/// app cache folder; its sibling `files` folder is the durable data folder.
Future<Directory> appDataDirectory() async {
  final directory = Directory(_dataPath());
  if (!await directory.exists()) {
    await directory.create(recursive: true);
  }
  return directory;
}

String _dataPath() {
  if (Platform.isWindows) {
    final base =
        Platform.environment['LOCALAPPDATA'] ??
        Platform.environment['APPDATA'] ??
        Directory.current.path;
    return p.join(base, 'AnimediaBrah');
  }

  if (Platform.isAndroid) {
    return p.join(Directory.systemTemp.parent.path, 'files');
  }

  final home =
      Platform.environment['HOME'] ??
      Platform.environment['USERPROFILE'] ??
      Directory.current.path;
  return p.join(home, '.animediabrah');
}
