---
id: 720
title: "Reader header: hover reveal and progress caption"
phase: 7
type: feature
status: in-progress
labels: [polish, reader]
milestone: M7a
blocked_by: [719]
features: [F-RDR-08]
modules: [reader]
---

# 720 · Reader header: hover reveal and progress caption

## Goal
On desktop hovering the top edge reveals the header; the header shows `34 % · 2 h 10 min left`. Keep × (no new icon; DESIGN 6.5 unchanged).

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan A2
- docs/modules/reader.md

## Tasks
- [ ] Widget tests for hover reveal and the caption (uses `bookProgressProvider`, `bookRemainingProvider`).
- [ ] Update reader chrome goldens and view them.

## Acceptance
- × is reachable on desktop without a click; caption matches the detail page.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
