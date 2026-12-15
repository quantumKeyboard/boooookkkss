---
id: 519
title: "Export cross-chapter highlights in full"
phase: 5
type: bug
status: done
labels: [app, annotations]
milestone: M5
blocked_by: []
features: [F-ANN-04]
modules: [annotations]
---

# 519 · Export cross-chapter highlights in full

From the M5 review (`harness/reviews/M5.md`, defect D2, severity Medium).

## Problem
`captureRange` (`app/lib/features/annotations/annotation_actions.dart:17`) takes the quote from the start chapter only, so a highlight crossing chapters exports only its first part.

## Tasks
- [x] The export uses the full text of every chapter the range touches, joined like `rangeText` (shares the T518 path).
- [x] Exporter test: a highlight from the end of chapter 2 into chapter 3 exports both parts.

## Acceptance
- The tasks' tests pass; see M5.md for the reviewer's acceptance wording.

## Verify
```bash
bash scripts/verify.sh --changed
```
