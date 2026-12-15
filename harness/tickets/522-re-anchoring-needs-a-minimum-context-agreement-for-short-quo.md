---
id: 522
title: "Re-anchoring needs a minimum context agreement for short quotes"
phase: 5
type: bug
status: done
labels: [domain, annotations]
milestone: M5
blocked_by: []
features: [F-ANN-02]
modules: [annotations]
---

# 522 · Re-anchoring needs a minimum context agreement for short quotes

From the M5 review (`harness/reviews/M5.md`, defect D5, severity Low-Medium).

## Problem
`reanchor` (`packages/domain/lib/src/annotation.dart:198-226`) keeps the best candidate with no floor, so after a book file changes a short quote with no prefix/suffix agreement can move to an unrelated match and be written back.

## Tasks
- [x] A quote under 16 squeezed units with zero prefix and suffix agreement is not moved; it stays orphaned ("text not found").
- [x] Unit/property test for that; the existing property tests still pass.

## Acceptance
- The tasks' tests pass; see M5.md for the reviewer's acceptance wording.

## Verify
```bash
bash scripts/verify.sh --changed
```
