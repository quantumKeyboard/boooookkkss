---
id: 524
title: "Bookmark mark uses OrnamentIcon.bookmark"
phase: 5
type: bug
status: todo
labels: [app, design]
milestone: M5
blocked_by: []
features: [F-ANN-03]
modules: [annotations]
---

# 524 · Bookmark mark uses OrnamentIcon.bookmark

From the M5 review (`harness/reviews/M5.md`, defect D7, severity Low).

## Problem
The page bookmark mark uses Material's `Icons.bookmark` (`annotated_page.dart:266-271`); VISUAL_SPEC §3.8 defines the ornament bookmark (`OrnamentIcon.bookmark`, stroke 1.5).

## Tasks
- [ ] Use the ornament icon from design_system.
- [ ] Widget test finds the ornament painter at `bookmark-mark-<page>`; the owner OKs the look (M5 checklist item 8).

## Acceptance
- The tasks' tests pass; see M5.md for the reviewer's acceptance wording.

## Verify
```bash
bash scripts/verify.sh --changed
```
