import 'package:flutter/widgets.dart';

import '../../../../core/theme/app_icons.dart';

/// The four top-level destinations shared by the bottom nav and the sidebar.
class AppDestination {
  const AppDestination({
    required this.label,
    required this.icon,
    required this.route,
  });

  final String label;
  final IconData icon;
  final String route;

  String get navKey => 'nav-${label.toLowerCase()}';
}

const List<AppDestination> appDestinations = [
  AppDestination(label: 'Home', icon: AppIcons.house, route: '/home'),
  AppDestination(label: 'Library', icon: AppIcons.books, route: '/library'),
  AppDestination(
    label: 'Downloads',
    icon: AppIcons.downloadSimple,
    route: '/downloads',
  ),
  AppDestination(label: 'Profile', icon: AppIcons.user, route: '/profile'),
];
