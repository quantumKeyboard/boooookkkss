---
id: 518
title: "Export long highlights in full"
phase: 5
type: bug
status: done
labels: [app, annotations]
milestone: M5
blocked_by: []
features: [F-ANN-04]
modules: [annotations]
---

# 518 · Export long highlights in full

From the M5 review (`harness/reviews/M5.md`, defect D1, severity Medium).

## Problem
The export and the Notes list show the stored quote, which is capped at 1,000 UTF-16 units, so longer highlights are silently cut (`packages/domain/lib/src/annotation.dart:13-14,126-131`, `packages/annotations/lib/src/markdown.dart:104`).

## Tasks
- [x] `AnnotationExporter` reads each highlight's full text from chapter text at export time, off the UI isolate, and passes copies with the full quote to `renderMarkdown` (no interface change).
- [x] If the book can't be opened, export the stored quote followed by `…`.
- [x] Exporter test with a fake document: a 3,000-unit highlight exports in full.

## Acceptance
- The tasks' tests pass; see M5.md for the reviewer's acceptance wording.

## Verify
```bash
bash scripts/verify.sh --changed
```
