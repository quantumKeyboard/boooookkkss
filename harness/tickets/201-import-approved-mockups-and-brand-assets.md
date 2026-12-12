---
id: 201
title: "Import approved mockups and brand assets"
phase: 2
type: chore
status: todo
labels: [design]
milestone: M2
blocked_by: [199]
features: [F-DS-05]
modules: [design_system]
---

# 201 · Import approved mockups and brand assets

## Goal
Bring the owner's approved mockups and logo into the repo as the reference for goldens.

## Read first
- docs/design/mockups/README.md
- docs/DESIGN.md §6

## Tasks
- [ ] Check `docs/design/mockups/` contains the files listed in its README and `app/assets/brand/` contains the logo files.
- [ ] If present: write `docs/design/VISUAL_SPEC.md` — per screen, a measured description (spacing, sizes, type roles, colours by token name) read from the mockups. Flag any mockup detail that contradicts DESIGN §6 as a question in the ticket.
- [ ] If missing: set `status: blocked` with Needs owner.

## Acceptance
- VISUAL_SPEC.md covers every mockup.

## Verify
```bash
ls docs/design/mockups app/assets/brand
```

## Out of scope
- Building components

## Needs owner (only if blocked)
Place approved mockups in docs/design/mockups/ and logo files (PNG 1024², SVG if available) in app/assets/brand/.
