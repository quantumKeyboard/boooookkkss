---
id: 205
title: "Components batch 2 + gallery"
phase: 2
type: feature
status: done
labels: [design]
milestone: M2
blocked_by: [204]
features: [F-DS-03]
modules: [design_system]
---

# 205 · Components batch 2 + gallery

## Goal
ContinuePill, BottomSheetSurface, StatTile (neubrutalist), FloatingTabBar (+ separate search button), SideNav, and a gallery app.

## Read first
- docs/modules/design_system.md
- docs/design/VISUAL_SPEC.md
- docs/DESIGN.md §5

## Tasks
- [x] Implement with goldens.
- [x] `packages/design_system/example/` gallery listing every component in states (default, pressed, disabled, light/dark reader where relevant).

## Acceptance
- F-DS-03 acceptance met.

## Verify
```bash
bash scripts/verify.sh --changed
cd packages/design_system/example && flutter build windows --debug
```

## Out of scope
- App routing
