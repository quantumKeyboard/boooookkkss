---
id: 317
title: "Reader integration tests on Windows and the emulator, with timings"
phase: 3
type: feature
status: todo
labels: [reader, perf, android]
milestone: M3
blocked_by: [313, 314, 315, 316]
features: [F-RDR-01, F-RDR-02, F-RDR-03, F-RDR-04, F-RDR-05, F-RDR-06]
modules: [reader]
---

# 317 · Reader integration tests on Windows and the emulator, with timings

## Goal
Prove the reader end to end on both platforms and measure the §12 budgets.

## Read first
- DESIGN §12
- docs/adr/0009-continuous-layout.md

## Tasks
- [ ] `integration_test/reader_test.dart`: open EPUB + PDF by path, page text, search, TOC, paged switch, close and reopen restores the anchor; runs on Windows and emulator-5554 (fonts, reopen-by-path on Android).
- [ ] 30 s profile-mode scroll test on desktop: no frame > 32 ms; tile cache under its cap.
- [ ] Time open-to-first-page (first open and cached layout) and first tile on Windows (Release/profile) and the emulator; write them into PROGRESS and ADR 0009's Consequences.

## Acceptance
- All F-RDR acceptance steps that can be automated pass on both platforms; timings recorded.

## Verify
```bash
cd app && flutter test integration_test -d windows
cd app && flutter test integration_test -d emulator-5554
cd app && flutter drive --profile ... (scroll test)
```

## Out of scope
- Anything not in Tasks.
