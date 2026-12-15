---
id: 520
title: "Note marker only after the note's last glyph"
phase: 5
type: bug
status: done
labels: [app, annotations]
milestone: M5
blocked_by: []
features: [F-ANN-01]
modules: [annotations]
---

# 520 · Note marker only after the note's last glyph

From the M5 review (`harness/reviews/M5.md`, defect D3, severity Low).

## Problem
`annotated_page.dart:247-249,355-363` draws the note marker on every page the note spans; the spec says after its last glyph.

## Tasks
- [x] Draw the marker only on the page that holds the range's last glyph.
- [x] Widget test: a note crossing pages 4→5 paints its marker on page 5 only.

## Acceptance
- The tasks' tests pass; see M5.md for the reviewer's acceptance wording.

## Verify
```bash
bash scripts/verify.sh --changed
```
