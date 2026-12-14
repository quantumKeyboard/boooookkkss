---
id: 311
title: "Reader header and chrome"
phase: 3
type: feature
status: done
labels: [reader, design]
milestone: M3
blocked_by: [309]
features: [F-RDR-03]
modules: [reader, design_system]
---

# 311 · Reader header and chrome

## Goal
Header band with title, `A` and `×`; tap centre toggles chrome; header hides on scroll.

## Read first
- DESIGN §4.1, §6.5
- docs/design/VISUAL_SPEC.md (reader)

## Tasks
- [x] Header per VISUAL_SPEC using the theme's headerBand; `×` closes to where you came from; `A` opens the sheet (T312).
- [x] Centre tap toggles; scroll hides; fades only (reduce-motion respected).
- [x] Desktop: Esc closes the sheet/reader; arrow/PageUp/PageDown scroll.

## Acceptance
- Widget tests for toggle, hide-on-scroll and close; golden of the header in Ink and Paper.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Sheet contents (T312).
