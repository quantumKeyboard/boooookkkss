---
id: 611
title: "Underline budget: no cost to scroll"
phase: 6
type: feature
status: done
labels: [app, reader, perf]
milestone: M6
blocked_by: [610]
features: [F-VOC-03]
modules: [dictionary, reader]
---

# 611 · Underline budget: no cost to scroll

## Goal
Underlines cost under 5 ms per page text pass and never break the scroll budget.

## Read first
- docs/DESIGN.md section 12
- app/integration_test/annotations_perf_test.dart (T521: the pattern)

## Tasks
- [x] Unit benchmark: 300-word page, 50 saved forms, cold and cached lemma set: under 5 ms.
- [x] Profile integration test (Windows): scroll 30 s through P&P with 100 saved words; record frame timings; compare with T521's numbers (worst frame 8 ms or less there). Skip rules as in T521.
- [x] Record the numbers in PROGRESS.

## Acceptance
- Both measurements recorded and within budget.

## Verify
```bash
bash scripts/verify.sh --changed
cd app && flutter test integration_test/vocab_perf_test.dart -d windows --profile
```

## Out of scope
- Emulator profile run.
