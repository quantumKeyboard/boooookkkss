---
id: 204
title: "Components batch 1 with goldens"
phase: 2
type: feature
status: done
labels: [design]
milestone: M2
blocked_by: [202]
features: []
modules: [design_system]
---

# 204 · Components batch 1 with goldens

## Goal
RoundIconButton, SectionCaps, OrnamentDivider (+4 stroke icons), GradientProgressBar, Ribbon, CoverCard.

## Read first
- docs/modules/design_system.md
- docs/design/VISUAL_SPEC.md

## Tasks
- [x] Implement each with doc comments and a golden test (dark chrome).
- [x] Ornament icons are original CustomPainter strokes (spectacles, open book, quill, bookmark).

## Acceptance
- Each component has a golden; goldens committed.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Screens
