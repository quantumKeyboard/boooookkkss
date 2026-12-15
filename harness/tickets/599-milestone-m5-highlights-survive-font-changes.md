---
id: 599
title: "Milestone M5: highlights survive font changes"
phase: 5
type: milestone
status: done
labels: [milestone]
milestone: M5
blocked_by: [501, 502, 503, 504, 505, 506, 507, 508, 509, 510, 511, 512, 513, 514, 515, 517, 518, 519, 520, 521, 522, 523, 524]
features: [F-ANN-01, F-ANN-02, F-ANN-03, F-ANN-04]
modules: [annotations]
---

# 599 · Milestone M5: highlights survive font changes

## Goal
Close Phase 5 (prompts.md 'Closing a phase'); project review #1 (evaluator, phases 2–5).

## Read first
- prompts.md

## Tasks
- [x] Gate: verify --full, Windows release build, debug APK, integration tests on the emulator.
- [x] Evaluator subagent → harness/reviews/M5.md; every defect becomes a 5xx ticket blocking this one.
- [x] Owner checklist; OWNER_TODO; wait for acceptance.

## Acceptance
- The owner highlights and annotates a real book, changes font size and margins, and the highlights stay on their text; accepts M5.

## Verify
```bash
bash scripts/verify.sh --full
```

## Out of scope
- Anything not in Tasks.

## Needs owner
- Try highlights, notes, bookmarks and export on the laptop and the phone; decide the open items in OWNER_TODO ("From M5").

## Closed
2026-12-15: accepted by the owner. T516 (cache MB cap) and T525 (one-chapter open time) stay open, carried past M5
for the owner's decision (OWNER_TODO "From M5").
