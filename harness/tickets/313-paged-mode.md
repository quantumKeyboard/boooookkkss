---
id: 313
title: "Paged mode"
phase: 3
type: feature
status: todo
labels: [reader]
milestone: M3
blocked_by: [312]
features: [F-RDR-02]
modules: [reader]
---

# 313 · Paged mode

## Goal
One page per screen, switchable per book from the sheet, position kept.

## Read first
- docs/modules/reader.md
- docs/adr/0009-continuous-layout.md

## Tasks
- [ ] `PagedReaderView` (PageView over the same layout; tap left/right edges and swipe; keys on desktop).
- [ ] Switching modes keeps the anchor (no relayout).
- [ ] Fade-only transition.

## Acceptance
- Test: switch scroll → paged → scroll keeps the anchor; mode persists per book.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks.
