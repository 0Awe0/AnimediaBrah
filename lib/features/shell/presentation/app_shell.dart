import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import 'widgets/app_sidebar.dart';
import 'widgets/pill_bottom_nav.dart';

/// Adaptive shell: a floating pill bar on phones, a labelled sidebar on
/// tablets and desktop. Branch state is preserved by [StatefulShellRoute].
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const double sidebarBreakpoint = 840;

  void _select(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= sidebarBreakpoint;

        if (wide) {
          return Scaffold(
            backgroundColor: colors.background,
            body: Row(
              children: [
                AppSidebar(
                  currentIndex: navigationShell.currentIndex,
                  onSelect: _select,
                ),
                Expanded(child: navigationShell),
              ],
            ),
          );
        }

        return Scaffold(
          backgroundColor: colors.background,
          body: navigationShell,
          bottomNavigationBar: PillBottomNav(
            currentIndex: navigationShell.currentIndex,
            onSelect: _select,
          ),
        );
      },
    );
  }
}
