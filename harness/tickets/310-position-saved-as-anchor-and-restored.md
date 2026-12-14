---
id: 310
title: "Position saved as anchor and restored"
phase: 3
type: feature
status: done
labels: [reader]
milestone: M3
blocked_by: [309]
features: [F-RDR-05]
modules: [reader, data]
---

# 310 · Position saved as anchor and restored

## Goal
Closing and reopening restores the exact anchor; relayout keeps the same text on screen.

## Read first
- docs/modules/reader.md (ReaderController)
- DESIGN §8

## Tasks
- [x] `reportPosition` saves via ProgressRepo debounced (1 s) and on pause/close/dispose; percent from page index.
- [x] Open restores the saved anchor to the top of the viewport (`PageGeometry.locate`).
- [x] Font-size/window change: relayout, then put the same anchor back at the top.

## Acceptance
- Tests: reopen restores the exact anchor; after a font-size change the top anchor is the same glyph (± the line it sits on).

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Sync of progress (Phase 8).
