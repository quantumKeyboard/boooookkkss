---
id: 619
title: "Vocabulary export: manual and auto-sync to Vocabulary/"
phase: 6
type: feature
status: in-progress
labels: [app, vault, dictionary]
milestone: M6
blocked_by: [612, 614, 615, 618]
features: [F-VOC-04]
modules: [dictionary, annotations]
---

# 619 · Vocabulary export: manual and auto-sync to Vocabulary/

## Goal
Saved words are exported as one note per word into `<notes folder>/Vocabulary/`, manually and by auto-sync.

## Read first
- docs/modules/dictionary.md 'The notes folder'
- app/lib/features/annotations/exporter.dart
- app/lib/features/annotations/auto_sync.dart
- app/lib/features/annotations/export_footer.dart

## Tasks
- [ ] `VocabExporter` (shares the exporter's write queue): `exportWord(lemma)` (rewrites the file, or deletes it when no card is left), `exportAll()`; book note names come from the same name allocation as `Books/` so the `[[links]]` resolve.
- [ ] Auto-sync: `VocabRepo.changes` joins the annotation auto-sync (debounce 1 s per lemma, flush on pause/exit, catch-up after start); one switch for both; a failure is shown once.
- [ ] A shared export footer in the Vault (Words and Notes) and the notes sheet: folder label, Change folder, **Export all**, Auto-sync switch; Words' Export writes every word.
- [ ] Tests with the fake target and a temp directory: files named by lemma; two books -> one file with two blocks and two links; removing the last card deletes the file; auto-sync timing; a flush on pause; links match the `Books/` file names.

## Acceptance
- F-VOC-04 holds in tests: export writes one note per word linking `[[Book Title]]`, manually and automatically.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Android end-to-end (621).
