---
id: 714
title: "Phase 7 integration tests on Windows and the emulator"
phase: 7
type: chore
status: in-progress
labels: [stats, testing]
milestone: M7
blocked_by: [708, 709, 710, 713]
features: [F-STA-01, F-STA-02, F-STA-03]
modules: [stats]
---

# 714 · Phase 7 integration tests on Windows and the emulator

## Goal
End-to-end proof that reading makes a session, the detail shows the time left and the Stats page shows it, with a controlled clock.

## Read first
- app/integration_test/ (existing flows and helpers)
- docs/modules/stats.md 'Tests'

## Tasks
- [ ] Integration test with `clockProvider` overridden by a clock the test advances: open a fixture book, scroll, advance 3 min, assert one session with 120 s active and charsRead > 0 after the scanner finishes; leave and reopen later for a second session; assert the detail's remaining line text; open Stats and assert the tiles and today's heatmap level.
- [ ] Idle pause: input, advance 5 min with no input, input again -> 120 s credited. Run on Windows (`-d windows`) and the emulator (`-d emulator-5554`).

## Acceptance
- Both targets pass.

## Verify
```bash
bash scripts/verify.sh --full
```

## Out of scope
- Anything not exercised by the three features.
