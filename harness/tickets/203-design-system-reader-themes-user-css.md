---
id: 203
title: "design_system: reader themes + user CSS"
phase: 2
type: feature
status: todo
labels: [design, reader]
milestone: M2
blocked_by: [202]
features: [F-DS-02]
modules: [design_system]
---

# 203 · design_system: reader themes + user CSS

## Goal
Reader themes as data and conversion to MuPDF user CSS.

## Read first
- docs/DESIGN.md §6.4–6.5
- docs/modules/design_system.md

## Tasks
- [ ] `ReaderTheme` ×6 and `ReaderTypography` (family, size, line height, margins, first-line indent).
- [ ] `toUserCss()`; a test that renders a fixture EPUB page through reader_ffi with Ink and Paper CSS and asserts background pixel colour (integration-style test on Windows host).

## Acceptance
- F-DS-02 acceptance met.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Reader sheet UI (Phase 3)
