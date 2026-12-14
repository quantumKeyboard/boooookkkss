---
id: 414
title: "Home and the pill show covers; opened files join the library"
phase: 4
type: feature
status: done
labels: [app, library]
milestone: M4
blocked_by: [410]
features: [F-LIB-03]
modules: [library]
---

# 414 · Home and the pill show covers; opened files join the library

## Goal
The Phase 3 stopgaps use the library: Home recents with covers, the continue pill thumbnail, picker-opened books listed under 'Opened files'.

## Read first
- docs/design/VISUAL_SPEC.md §3.7 §5.4
- app/lib/features/home/home_screen.dart
- app/lib/shell/continue_reading.dart

## Tasks
- [x] Tests first. Recent books row of covers (112 × 168) on Home; Open a book… stays; ContinueReading carries the cover so the pill shows it; books with rootId null appear in Currently Reading / an 'Opened files' shelf.
- [x] Delete the Phase 3 placeholder text styling that the grid replaces; keep the existing Home keys the integration tests use.

## Acceptance
- Home and the pill show covers when present and the tile fallback otherwise; Phase 3 home tests updated, not deleted.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- The Home streak and highlights blocks (later phases).
