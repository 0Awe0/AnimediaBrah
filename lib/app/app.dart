import 'package:material_ui/material_ui.dart';

import '../core/constants/app_info.dart';
import '../features/home/presentation/home_screen.dart';

/// Root widget. Theme, routing, and shell wiring grow here in later phases.
class AnimediaBrahApp extends StatelessWidget {
  const AnimediaBrahApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppInfo.name,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(brightness: Brightness.dark, useMaterial3: true),
      home: const HomeScreen(),
    );
  }
}
