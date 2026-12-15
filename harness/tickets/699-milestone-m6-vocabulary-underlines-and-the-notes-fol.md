---
id: 699
title: "Milestone M6: vocabulary, underlines and the notes folder"
phase: 6
type: milestone
status: done
labels: [milestone]
milestone: M6
blocked_by: [601, 602, 603, 604, 605, 606, 607, 608, 609, 610, 611, 612, 613, 614, 615, 616, 617, 618, 619, 620, 621, 622]
features: [F-VOC-01, F-VOC-02, F-VOC-03, F-VOC-04, F-VOC-05]
modules: [dictionary]
---

# 699 · Milestone M6: vocabulary, underlines and the notes folder

## Goal
Close Phase 6 (prompts.md 'Closing a phase'). No review report at M6 (only M5 and M10).

## Read first
- prompts.md

## Tasks
- [x] Gate: `verify.sh --full`, `flutter build windows`, `flutter build apk --debug`, integration tests on the emulator.
- [x] Owner checklist; OWNER_TODO (database upload, manifest, the Phase 5 leftovers); wait for acceptance; flip F-VOC-0x only for fully verified features.

## Acceptance
- The owner looks up and saves words while reading, sees the underlines, finds them in the Vault and in `Vocabulary/`, sees all notes in the Vault's Notes section; accepts M6.

## Verify
```bash
bash scripts/verify.sh --full
```

## Out of scope
- Anything not in Tasks.

## Needs owner
- Try the vocabulary flow on the laptop and the phone (checklist at close); upload the database asset; decide the open items in OWNER_TODO.
