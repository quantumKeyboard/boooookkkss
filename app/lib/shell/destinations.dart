import 'package:material_ui/material_ui.dart';

/// The four top-level tabs, in the order of the tab bar and the sidebar.
enum AppDestination {
  home('/', 'Home', Icons.home_outlined),
  library('/library', 'Library', Icons.menu_book_outlined),
  vault('/vault', 'Vault', Icons.bookmarks_outlined),
  stats('/stats', 'Stats', Icons.insights_outlined);

  const AppDestination(this.path, this.label, this.icon);

  final String path;
  final String label;
  final IconData icon;

  /// The tab a location belongs to, or null for Search and Settings.
  static AppDestination? ofLocation(String location) {
    for (final d in values) {
      if (d == home ? location == '/' : location.startsWith(d.path)) return d;
    }
    return null;
  }
}

/// Routes outside the four tabs.
abstract final class AppRoutes {
  static const search = '/search';
  static const settings = '/settings';
}
