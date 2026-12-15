---
id: 708
title: "App: SessionRecorder wired into the reader"
phase: 7
type: feature
status: in-progress
labels: [app, stats, reader]
milestone: M7
blocked_by: [702, 703, 706, 707]
features: [F-STA-01]
modules: [stats, reader]
---

# 708 · App: SessionRecorder wired into the reader

## Goal
The reader records sessions: foreground, input, position, background, leaving.

## Read first
- docs/modules/stats.md 'SessionRecorder'
- app/lib/features/reader/reader_controller.dart, reader_screen.dart

## Tasks
- [ ] `clockProvider` (overridable `DateTime Function()`), `SessionRecorder` as described in the spec: a `Listener(behavior: translucent)` over the reader for pointer and wheel input, the key handler, `reportPosition` from the controller, `AppLifecycleListener`, 30 s checkpoint timer, op on background / end / every 5 min, save on dispose, a fresh tracker after `ended`. The Listener must not take gestures from the selection, tile or sheet code.
- [ ] Widget tests with a fake clock and the fake `BookDocument`: open -> advance 90 s -> leave = one row of 90 s; idle 5 min -> 120 s credited; pause lifecycle then resume in 10 min = one session, in 40 min = two; the saved row's `deviceId`, ops count; scrolling advances `charsRead` once lengths exist.
- [ ] Check on Windows that selection, scrolling, the sheet and the dictionary popup behave as before (existing integration tests).

## Acceptance
- Sessions appear in the database while reading; the Phase 3-6 reader tests still pass.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Showing sessions (709, 710).
