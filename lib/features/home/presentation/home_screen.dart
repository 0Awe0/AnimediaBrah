import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_info.dart';

/// Temporary landing canvas. Replaced by the real home screen in phase 1.7.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: Text(AppInfo.name)),
    );
  }
}
