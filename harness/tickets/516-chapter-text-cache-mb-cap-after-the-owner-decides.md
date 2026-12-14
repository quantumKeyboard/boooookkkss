---
id: 516
title: "Chapter-text cache: MB cap (after the owner decides)"
phase: 5
type: feature
status: blocked
labels: [native, annotations]
milestone: M5
blocked_by: [503]
features: [F-ANN-02]
modules: [libreader]
---

# 516 · Chapter-text cache: MB cap (after the owner decides)

## Goal
Apply the owner's decision on the chapter-text cache cap (503's numbers).

## Read first
- harness/reviews/OWNER_TODO.md
- docs/modules/libreader.md

## Tasks
- [ ] Implement the decided cap in lr_text.c; update libreader.md's note (owner-approved edit); native test that a big chapter evicts others.

## Acceptance
- `bash scripts/verify.sh --native`.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks.

## Needs owner
- The MB cap value (503 gives the numbers).
