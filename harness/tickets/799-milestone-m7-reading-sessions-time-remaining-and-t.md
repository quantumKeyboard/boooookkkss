---
id: 799
title: "Milestone M7: reading sessions, time remaining and the Stats page"
phase: 7
type: milestone
status: in-progress
labels: [milestone]
milestone: M7
blocked_by: [701, 702, 703, 704, 705, 706, 707, 708, 709, 710, 711, 712, 713, 714, 715]
features: [F-STA-01, F-STA-02, F-STA-03]
modules: [stats]
---

# 799 · Milestone M7: reading sessions, time remaining and the Stats page

## Goal
Close Phase 7 (prompts.md 'Closing a phase'). No review report at M7 (only M5 and M10).

## Read first
- prompts.md

## Tasks
- [x] Gate: `verify.sh --full`, `flutter build windows`, `flutter build apk --debug`, integration tests on the emulator.
- [ ] Owner checklist; OWNER_TODO; wait for acceptance; flip F-STA-0x only for fully verified features.

## Acceptance
- The owner reads on the laptop and the phone, sees sessions, the time remaining on a book's detail and the Stats page; accepts M7.

## Verify
```bash
bash scripts/verify.sh --full
```

## Out of scope
- Anything not in Tasks. Home's streak and time-left (not a Phase 7 feature).

## Needs owner
- Read for a few minutes on each device (checklist at close).
