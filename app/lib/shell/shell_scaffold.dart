import 'dart:math' as math;

import 'package:design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/annotations/auto_sync.dart';
import '../features/library/library_providers.dart';
import '../features/reader/reader_screen.dart';
import '../features/library/library_cover.dart';
import 'continue_reading.dart';
import 'destinations.dart';
import 'form_factor.dart';

/// The navigation frame around every top-level screen (VISUAL_SPEC §5.11).
///
/// Phone: content, then the continue pill, then the floating tab bar with the search button.
/// Desktop: the sidebar, then the content with the pill at the bottom of the content area.
///
/// The content is laid out under the pill and tab bar; the shell reports the space they take as
/// `MediaQuery.padding.bottom` (tab bar 64 + 12 + 12 + pill 72 + 12 = 172, or 88 without the pill,
/// plus the system inset), so scroll views pad themselves with it.
class ShellScaffold extends ConsumerWidget {
  const ShellScaffold({super.key, required this.location, required this.child});

  /// The current route path (decides the highlighted tab).
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final formFactor = ref.watch(formFactorProvider);
    ref.watch(libraryStartupProvider); // starts the library scans
    ref.watch(annotationAutoSyncProvider); // Markdown auto-sync, when on
    final reading = ref.watch(continueReadingProvider);
    final pill = reading == null
        ? null
        : ContinuePill(
            title: reading.title,
            caption: reading.caption,
            cover: ref.watch(coverImageProvider(reading.coverPath)),
            onOpen: () => openReader(context, reading.bookId),
          );
    final tab = AppDestination.ofLocation(location);
    return Scaffold(
      backgroundColor: BkColors.ink,
      body: switch (formFactor) {
        FormFactor.phone => _Phone(tab: tab, pill: pill, child: child),
        FormFactor.desktop => _Desktop(
          tab: tab,
          location: location,
          pill: pill,
          child: child,
        ),
      },
    );
  }
}

class _Phone extends StatelessWidget {
  const _Phone({required this.tab, required this.pill, required this.child});

  final AppDestination? tab;
  final Widget? pill;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final safeBottom = media.padding.bottom;
    final stack = 64 + 12 + 12 + (pill == null ? 0 : 72 + 12);
    return Stack(
      children: [
        Positioned.fill(
          child: MediaQuery(
            data: media.copyWith(
              padding: media.padding.copyWith(bottom: safeBottom + stack),
            ),
            child: child,
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 12 + safeBottom,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (pill != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: pill,
                ),
              FloatingTabBar(
                items: [
                  for (final d in AppDestination.values)
                    TabItem(icon: d.icon, label: d.label),
                ],
                // -1: Search and Settings highlight no tab.
                selectedIndex: tab?.index ?? -1,
                onSelected: (i) => context.go(AppDestination.values[i].path),
                onSearch: () => context.go(AppRoutes.search),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Desktop extends ConsumerWidget {
  const _Desktop({
    required this.tab,
    required this.location,
    required this.pill,
    required this.child,
  });

  final AppDestination? tab;
  final String location;
  final Widget? pill;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shelves = ref.watch(shelvesProvider);
    final filter = ref.watch(libraryFilterProvider);
    return Row(
      children: [
        SideNav(
          logo: Image.asset(
            'assets/brand/logo x2.png',
            fit: BoxFit.cover,
            cacheWidth: 84,
            excludeFromSemantics: true,
          ),
          destinations: [
            for (final d in AppDestination.values)
              SideNavDestination(
                icon: d.icon,
                label: d.label,
                shelves: d == AppDestination.library
                    ? [
                        for (final shelf in shelves)
                          SideNavShelf(
                            name: shelf.title,
                            count: shelf.count,
                            selected: filter.shelfId == shelf.id,
                            onTap: () {
                              final f = ref.read(
                                libraryFilterProvider.notifier,
                              );
                              // Selecting the shown shelf again clears the filter.
                              f.selectShelf(
                                filter.shelfId == shelf.id ? null : shelf.id,
                              );
                              context.go(AppDestination.library.path);
                            },
                          ),
                      ]
                    : const [],
              ),
          ],
          selectedIndex: tab?.index ?? -1,
          settingsSelected: location == AppRoutes.settings,
          onSelected: (i) => context.go(AppDestination.values[i].path),
          onSearch: () => context.go(AppRoutes.search),
          onSettings: () => context.go(AppRoutes.settings),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final pillWidth = math.min(560.0, box.maxWidth - 64);
              return Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.all(BkSpacing.desktopGutter),
                      child: child,
                    ),
                  ),
                  if (pill != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 24,
                      child: Center(
                        child: SizedBox(width: pillWidth, child: pill),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
