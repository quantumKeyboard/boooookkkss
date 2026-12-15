---
id: 702
title: "Domain: SessionTracker (foreground, idle pause, credit cap, breaks)"
phase: 7
type: feature
status: in-progress
labels: [domain, stats]
milestone: M7
blocked_by: [701]
features: [F-STA-01]
modules: [stats, domain]
---

# 702 · Domain: SessionTracker (foreground, idle pause, credit cap, breaks)

## Goal
The pure state machine that turns input, foreground and background events into one session row, tested with passed-in times (no real waiting).

## Read first
- docs/modules/stats.md 'Definitions' and `SessionTracker`
- packages/domain/lib/src/stats.dart

## Tasks
- [ ] `SessionTrackerConfig` and `SessionTracker` with `input`, `position` (time only here; chars in 703), `foreground`, `background`, `snapshot`, `close`, `ended`. The tracker never reads a clock.
- [ ] Rules: creation is input; idle limit 120 s credits exactly 120 s then pauses until the next input; background stops crediting beyond the limit; a gap >= 30 min sets `ended` (the pre-gap snapshot is the final row); under 5 s active -> `snapshot`/`close` return null; `endedAt` = last credited moment.
- [ ] Table tests with a fake clock (a `DateTime` counter): continuous reading, a 100 s page then input (100 s credited), a 5 min gap (120 s credited, resumes), background for 10 s and for 40 min, input after 31 min (ended), 4 s session (null), many inputs inside one second, snapshot twice is idempotent, a session crossing midnight stays one row with `startedAt`'s day.

## Acceptance
- All transitions covered by tests using a fake clock; no `Timer`, no `DateTime.now()` in the tracker.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Characters read (703). Timers and lifecycle wiring (708).
