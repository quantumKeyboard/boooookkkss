import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/home/home_screen.dart';
import '../features/detail/book_detail_screen.dart';
import '../features/library/library_screen.dart';
import '../features/reader/reader_screen.dart';
import '../features/search/search_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/stats/book_stats_screen.dart';
import '../features/stats/stats_screen.dart';
import '../features/vault/vault_screen.dart';
import 'destinations.dart';
import 'shell_scaffold.dart';

/// Switching tabs is a 120 ms fade (VISUAL_SPEC §5.11); none under "reduce motion".
Page<void> _fade(GoRouterState state, Widget child) =>
    CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: const Duration(milliseconds: 120),
      reverseTransitionDuration: const Duration(milliseconds: 120),
      transitionsBuilder: (context, animation, secondary, child) =>
          MediaQuery.maybeDisableAnimationsOf(context) ?? false
          ? child
          : FadeTransition(opacity: animation, child: child),
    );

/// The app's routes: the four tabs plus Search and Settings inside the adaptive shell; the book detail and the reader
/// full-screen above it.
GoRouter createRouter({String initialLocation = '/'}) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    ShellRoute(
      builder: (context, state, child) =>
          ShellScaffold(location: state.uri.path, child: child),
      routes: [
        GoRoute(
          path: AppDestination.home.path,
          pageBuilder: (c, s) => _fade(s, const HomeScreen()),
        ),
        GoRoute(
          path: AppDestination.library.path,
          pageBuilder: (c, s) => _fade(s, const LibraryScreen()),
        ),
        GoRoute(
          path: AppDestination.vault.path,
          pageBuilder: (c, s) => _fade(s, const VaultScreen()),
        ),
        GoRoute(
          path: AppDestination.stats.path,
          pageBuilder: (c, s) => _fade(s, const StatsScreen()),
        ),
        GoRoute(
          path: AppRoutes.search,
          pageBuilder: (c, s) => _fade(s, const SearchScreen()),
        ),
        GoRoute(
          path: AppRoutes.settings,
          pageBuilder: (c, s) => _fade(s, const SettingsScreen()),
        ),
      ],
    ),
    GoRoute(
      path: bookDetailRoutePattern,
      builder: (context, state) =>
          BookDetailScreen(bookId: state.pathParameters['bookId']!),
    ),
    GoRoute(
      path: bookStatsRoutePattern,
      builder: (context, state) =>
          BookStatsScreen(bookId: state.pathParameters['bookId']!),
    ),
    GoRoute(
      path: readerRoutePattern,
      builder: (context, state) =>
          ReaderScreen(bookId: state.pathParameters['bookId']!),
    ),
  ],
);
