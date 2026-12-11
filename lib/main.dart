import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:media_kit/media_kit.dart';

import 'app/app.dart';
import 'core/background/download_background_tasks.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await initializeBackgroundDownloads();
  runApp(const ProviderScope(child: AnimediaBrahApp()));
}
