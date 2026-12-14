---
id: 511
title: "Markdown rendering (packages/annotations)"
phase: 5
type: feature
status: todo
labels: [annotations]
milestone: M5
blocked_by: [501]
features: [F-ANN-04]
modules: [annotations]
---

# 511 · Markdown rendering (packages/annotations)

## Goal
New pure-Dart package `packages/annotations`: `renderMarkdown`, `exportFileName`, `displayQuote`.

## Read first
- docs/modules/annotations.md 'packages/annotations'

## Tasks
- [ ] Create the package in the workspace (no new third-party dependency).
- [ ] Snapshot tests: frontmatter (YAML-escaped), quote blocks, notes, locations, bookmarks section, empty book.
- [ ] `displayQuote`: no stray spaces between Han/Kana characters (Phase 5 note 4); Thai/Latin spaces kept.
- [ ] `exportFileName`: Windows-reserved characters and names, length cap, collisions.

## Acceptance
- `dart test` in packages/annotations.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks.
