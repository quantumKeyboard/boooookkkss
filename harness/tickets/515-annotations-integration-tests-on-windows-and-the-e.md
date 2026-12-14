---
id: 515
title: "Annotations integration tests on Windows and the emulator"
phase: 5
type: feature
status: todo
labels: [app, annotations]
milestone: M5
blocked_by: [508, 510, 513]
features: [F-ANN-01, F-ANN-02, F-ANN-03, F-ANN-04]
modules: [annotations, reader]
---

# 515 · Annotations integration tests on Windows and the emulator

## Goal
End to end: select → highlight → note → reopen → change font size and margins → bookmark → list jumps → export + auto-sync.

## Read first
- app/integration_test/

## Tasks
- [ ] `app/integration_test/annotations_test.dart` on Windows and emulator-5554.
- [ ] Record the auto-sync delay.

## Acceptance
- Both green.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks.
