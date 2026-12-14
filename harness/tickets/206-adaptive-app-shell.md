---
id: 206
title: "Adaptive app shell"
phase: 2
type: feature
status: done
labels: [app, design]
milestone: M2
blocked_by: [205]
features: [F-DS-04]
modules: [design_system]
---

# 206 · Adaptive app shell

## Goal
Navigation skeleton for both platforms with placeholder screens.

## Read first
- docs/DESIGN.md §5
- app/CLAUDE.md
- docs/design/VISUAL_SPEC.md

## Tasks
- [x] `FormFactor` provider (platform + width).
- [x] Router (go_router) with Home, Library, Vault, Stats, Search, Settings placeholders.
- [x] Android: FloatingTabBar + search button + ContinuePill (fake data). Windows: SideNav + pill at bottom of content.
- [x] Golden tests of the shell at phone (412×915) and desktop (1440×900) sizes.

## Acceptance
- Goldens for both form factors; widget tests navigate every destination.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Real screen content
