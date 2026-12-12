import 'package:material_ui/material_ui.dart';

import 'package:media_kit/media_kit.dart';

import 'core/background/download_background_tasks.dart';
import 'features/profile/presentation/profile_gate.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await initializeBackgroundDownloads();
  runApp(const ProfileGate());
}
