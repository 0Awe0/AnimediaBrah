import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/web_links.dart';
import '../features/browser/presentation/browser_screen.dart';
import '../features/collections/presentation/collection_detail_screen.dart';
import '../features/collections/presentation/collections_screen.dart';
import '../features/downloads/presentation/downloads_screen.dart';
import '../features/history/presentation/history_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/library/presentation/library_detail_screen.dart';
import '../features/library/presentation/library_screen.dart';
import '../features/profile/presentation/about_screen.dart';
import '../features/profile/presentation/library_files_screen.dart';
import '../features/profile/presentation/licenses_screen.dart';
import '../features/profile/presentation/privacy_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/profile/presentation/settings_screen.dart';
import '../features/profile/presentation/stats_screen.dart';
import '../features/search/presentation/search_screen.dart';
import '../features/reader/presentation/manga_reader_screen.dart';
import '../features/shell/presentation/app_shell.dart';
import 'app_startup.dart';

/// App routes. The splash hands off to the adaptive shell; each tab keeps its
/// own navigation stack.
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/title/:libraryId',
        pageBuilder: (context, state) => _fadePage(
          context,
          state,
          LibraryDetailScreen(
            libraryId:
                int.tryParse(state.pathParameters['libraryId'] ?? '') ?? -1,
          ),
        ),
      ),
      GoRoute(
        path: '/settings',
        pageBuilder: (context, state) =>
            _fadePage(context, state, const SettingsScreen()),
      ),
      GoRoute(
        path: '/about',
        pageBuilder: (context, state) =>
            _fadePage(context, state, const AboutScreen()),
      ),
      GoRoute(
        path: '/licenses',
        pageBuilder: (context, state) =>
            _fadePage(context, state, const LicensesScreen()),
      ),
      GoRoute(
        path: '/privacy',
        pageBuilder: (context, state) =>
            _fadePage(context, state, const PrivacyScreen()),
      ),
      GoRoute(
        path: '/stats',
        pageBuilder: (context, state) =>
            _fadePage(context, state, const StatsScreen()),
      ),
      GoRoute(
        path: '/library-files',
        pageBuilder: (context, state) =>
            _fadePage(context, state, const LibraryFilesScreen()),
      ),
      GoRoute(
        path: '/',
        pageBuilder: (context, state) =>
            _fadePage(context, state, const AppStartup()),
      ),
      GoRoute(
        path: '/browse',
        pageBuilder: (context, state) {
          final uri = normalizeWebUri(state.uri.queryParameters['url'] ?? '');
          return _fadePage(
            context,
            state,
            BrowserScreen(
              initialUrl: uri,
              sourceQuery: state.extra is String ? state.extra as String : null,
              forPlayback: state.uri.queryParameters['playback'] == '1',
            ),
          );
        },
      ),
      GoRoute(
        path: '/search',
        pageBuilder: (context, state) =>
            _fadePage(context, state, const SearchScreen()),
      ),
      GoRoute(
        path: '/history',
        pageBuilder: (context, state) =>
            _fadePage(context, state, const HistoryScreen()),
      ),
      GoRoute(
        path: '/collections',
        pageBuilder: (context, state) =>
            _fadePage(context, state, const CollectionsScreen()),
      ),
      GoRoute(
        path: '/collections/:collectionId',
        pageBuilder: (context, state) {
          final collectionId =
              int.tryParse(state.pathParameters['collectionId'] ?? '') ?? -1;
          return _fadePage(
            context,
            state,
            CollectionDetailScreen(collectionId: collectionId),
          );
        },
      ),
      GoRoute(
        path: '/read/:chapterId',
        pageBuilder: (context, state) {
          final chapterId =
              int.tryParse(state.pathParameters['chapterId'] ?? '') ?? -1;
          return _fadePage(
            context,
            state,
            ReaderLauncher(chapterId: chapterId),
          );
        },
      ),
      StatefulShellRoute.indexedStack(
        pageBuilder: (context, state, navigationShell) => _fadePage(
          context,
          state,
          AppShell(navigationShell: navigationShell),
        ),
        branches: [
          _branch('/home', const HomeScreen()),
          _branch('/library', const LibraryScreen()),
          _branch('/downloads', const DownloadsScreen()),
          _branch('/profile', const ProfileScreen()),
        ],
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

StatefulShellBranch _branch(String path, Widget child) {
  return StatefulShellBranch(
    routes: [
      GoRoute(
        path: path,
        pageBuilder: (context, state) =>
            NoTransitionPage(key: state.pageKey, child: child),
      ),
    ],
  );
}

CustomTransitionPage<void> _fadePage(
  BuildContext context,
  GoRouterState state,
  Widget child,
) {
  final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  final duration = reduceMotion ? Duration.zero : AppMotion.gentle;

  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: AppMotion.softCurve),
        child: child,
      );
    },
  );
}
