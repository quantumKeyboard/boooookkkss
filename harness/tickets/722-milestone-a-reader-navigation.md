---
id: 722
title: "Milestone A: reader navigation"
phase: 7
type: milestone
status: done
labels: [polish, reader]
milestone: M7a
blocked_by: [716, 717, 718, 719, 720, 721]
features: [F-RDR-07, F-RDR-08]
modules: [reader]
---

# 722 · Milestone A: reader navigation

## Goal
Close chunk A: gate, owner checks, flip features.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- prompts.md Closing a phase
- docs/modules/reader.md

## Tasks
- [x] Gate (Windows full verify) done; emulator, builds and the owner check are batched at 752.
- [ ] Owner checklist (right click, jump back, header, keys) in chat and OWNER_TODO; wait for acceptance; flip F-RDR-07/08 only if every step verified; write PROGRESS.

## Acceptance
- Owner accepts chunk A.

## Verify
```bash
bash scripts/verify.sh --full
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.

## Needs owner
- Use it on the laptop (mouse and touchpad) and the phone.
