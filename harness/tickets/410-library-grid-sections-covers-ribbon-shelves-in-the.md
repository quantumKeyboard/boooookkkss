---
id: 410
title: "Library grid: sections, covers, ribbon, shelves in the sidebar"
phase: 4
type: feature
status: done
labels: [app, library]
milestone: M4
blocked_by: [408]
features: [F-LIB-03]
modules: [library, design_system]
---

# 410 · Library grid: sections, covers, ribbon, shelves in the sidebar

## Goal
The Library screen of VISUAL_SPEC §5.2 over real data.

## Read first
- docs/modules/library.md
- docs/design/VISUAL_SPEC.md §3.6 §5.2
- packages/design_system/lib/src/components/cover_card.dart

## Tasks
- [x] Tests first (fake providers; phone and desktop sizes). LibraryScreen replaces the placeholder: top bar with the mark and the `…` / `+` pill, Currently Reading first, then a section per shelf (titles via shelfTitles), lazy grids (sliver) so 1,000 books scroll smoothly.
- [x] CoverCard with the cover file (cacheWidth set), ribbon + % for in-progress books, fallback tile, cloud-only dimming, empty state with Add books.
- [x] Windows sidebar: the SideNavShelf rows from shelvesProvider; selecting one filters the library (route query), selecting again clears it.
- [x] Goldens: grid phone, grid desktop, empty state.

## Acceptance
- Currently Reading is first, then shelves alphabetically; a book in progress has ribbon and %; collisions show 'Fiction / Classics'.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Pull-out (T411), detail (T412).
