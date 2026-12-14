---
id: 512
title: "Manual Markdown export (Windows) and the export folder"
phase: 5
type: feature
status: done
labels: [app, annotations]
milestone: M5
blocked_by: [510, 511]
features: [F-ANN-04]
modules: [annotations]
---

# 512 · Manual Markdown export (Windows) and the export folder

## Goal
Export… in the Notes & highlights sheet writes one .md per book into a folder picked once.

## Read first
- docs/modules/annotations.md 'app'

## Tasks
- [x] Folder picker (file_selector), stored in `annotations.exportFolder`; writing off the UI isolate (temp + rename).
- [x] Export from the sheet: this book; from Library `…`: every book with annotations.
- [x] Tests with a temp directory: file written with frontmatter, quotes, notes, locations.

## Acceptance
- Widget/unit tests pass; checked by hand on Windows.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Android (514).
