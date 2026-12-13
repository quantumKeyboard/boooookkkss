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
- [ ] Header band / surface / accent values come from `docs/design/VISUAL_SPEC.md` §4 (owner-approved).
- [ ] `toUserCss` must never change WHAT is drawn: no `display:none`, generated content (`::before`/`::after`/`content`)
      or `text-transform`. Unit test: the CSS contains none of them for all six themes; doc-comment states the rule
      (see the reader-theme rule in docs/modules/design_system.md; libreader's page text fails otherwise, T108).
- [ ] Switch `app/lib/dev/engine_probe.dart`'s `probePaperRgba` (the only raw colour in `app/`) to the Paper theme's
      background from `design_system`; delete the constant and its "T203 will supply it" comment; keep the probe tests green.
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
