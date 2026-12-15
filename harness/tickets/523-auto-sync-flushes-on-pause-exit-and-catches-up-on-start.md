---
id: 523
title: "Auto-sync flushes on pause/exit and catches up on start"
phase: 5
type: bug
status: done
labels: [app, annotations]
milestone: M5
blocked_by: []
features: [F-ANN-04]
modules: [annotations]
---

# 523 · Auto-sync flushes on pause/exit and catches up on start

From the M5 review (`harness/reviews/M5.md`, defect D6, severity Low).

## Problem
`auto_sync.dart:47-55` drops pending changes on dispose; files changed while auto-sync was off or the app was closed are never rewritten; manual export and auto-sync can write the same `.tmp` at once (`export_target.dart:44-50`).

## Tasks
- [x] `dispose` (and app pause) flushes pending writes instead of dropping them; service test.
- [x] On start with auto-sync on, books whose annotations changed since the last export are rewritten.
- [x] Manual export and auto-sync share one write queue.

## Acceptance
- The tasks' tests pass; see M5.md for the reviewer's acceptance wording.

## Verify
```bash
bash scripts/verify.sh --changed
```
