---
id: 202
title: "design_system: tokens, gradients, typography, golden infra"
phase: 2
type: feature
status: done
labels: [design]
milestone: M2
blocked_by: [201]
features: [F-DS-01]
modules: [design_system]
---

# 202 · design_system: tokens, gradients, typography, golden infra

## Goal
The token layer and a golden-test setup that loads the real fonts.

## Read first
- docs/modules/design_system.md
- docs/DESIGN.md §6.1–6.2
- docs/design/VISUAL_SPEC.md

## Tasks
- [x] New packages (fonts, Riverpod, …): run the `dependency-vetting` skill and ask the owner before adding. In `app/` and
      `design_system`, import `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`.
- [x] Bundle OFL fonts (Oswald, Cormorant Garamond, Manrope, Andada Pro, Lora, Literata, Raleway, OpenDyslexic) with licence files; vet sources (Google Fonts / official repos).
- [x] `tokens.dart`, `gradients.dart`, `typography.dart`, `app_theme.dart`.
- [x] Golden test helper that loads bundled fonts (so goldens show real type) and renders on `ink`.
- [x] Unit test asserting every token equals DESIGN §6.1.

## Acceptance
- F-DS-01 acceptance met.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Components (204/205)
