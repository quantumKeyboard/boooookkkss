---
id: 621
title: "Phase 6 integration tests on Windows and the emulator"
phase: 6
type: feature
status: in-progress
labels: [app, test, android]
milestone: M6
blocked_by: [609, 610, 613, 614, 617, 619, 620]
features: [F-VOC-01, F-VOC-02, F-VOC-03, F-VOC-04, F-VOC-05]
modules: [dictionary, reader]
---

# 621 · Phase 6 integration tests on Windows and the emulator

## Goal
End-to-end tests prove the vocabulary flow and the notes folder on both platforms.

## Read first
- app/integration_test/ (T515's pattern)
- prompts.md 'Closing a phase' (emulator)

## Tasks
- [ ] Windows: open a fixture book, double-click a word, popup (fixture database), Save, the word is underlined (also its inflection, also in a second book), the Vault shows the card, Open in book, export, `Vocabulary/<word>.md` links the book note, remove, file gone.
- [ ] Android emulator: the database is absent, the popup offers Download, a local test server (a bad copy first, so a checksum error shows) then the good file, lookup works, save, underline, export through SAF into `Vocabulary/`, the Notes section lists an annotation and opens the reader. Desktop-only steps skip on Android as in M4/M5.
- [ ] Notes folder: a pre-existing flat file migrates into `Books/` on both platforms.

## Acceptance
- Both integration runs are green.

## Verify
```bash
bash scripts/verify.sh --full
cd app && flutter test integration_test -d emulator-5554
```

## Out of scope
- Real-bucket or real-network tests.
