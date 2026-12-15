---
id: 521
title: "Budgets with annotations: open and scroll with highlights"
phase: 5
type: bug
status: todo
labels: [app, annotations, perf]
milestone: M5
blocked_by: []
features: [F-ANN-01, F-RDR-01]
modules: [annotations]
---

# 521 · Budgets with annotations: open and scroll with highlights

From the M5 review (`harness/reviews/M5.md`, defect D4, severity Medium).

## Problem
With annotations present, `AnnotatedPage` fetches page text and `AnnotationVerifier` reads chapter text (194–312 ms on the one-chapter book, under the doc mutex that tile rendering needs). Open time and scroll perf were never measured with highlights.

## Tasks
- [ ] Profile-mode open-to-first-page for P&P and `one-chapter.epub`, each with about 50 highlights across chapters: under 400 ms with a cached layout.
- [ ] 30 s scroll with highlights: every frame under 32 ms.
- [ ] Record both numbers in PROGRESS; if a budget is missed, defer the verifier and page-text fetch until after the first tiles.

## Acceptance
- The tasks' tests pass; see M5.md for the reviewer's acceptance wording.

## Verify
```bash
bash scripts/verify.sh --changed
```
