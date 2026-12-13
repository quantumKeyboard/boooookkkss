---
id: 201
title: "Write VISUAL_SPEC.md (no mockups) and check brand assets"
phase: 2
type: chore
status: done
labels: [design]
milestone: M2
blocked_by: [199]
features: [F-DS-05]
modules: [design_system]
---

# 201 · Write VISUAL_SPEC.md (no mockups) and check brand assets

## Goal
There are no mockups and there will be none (owner decision, 2026-12-14). `docs/design/VISUAL_SPEC.md` is the visual
reference instead: the component tickets build to it and the owner checks the goldens and the shell against it at M2.

## Read first
- docs/DESIGN.md §4–§6
- docs/design/INSPIRATIONS.md (its **Pick:** lines are decisions the owner can reopen)
- app/assets/brand/ (the logo)

## Tasks
- [x] Write `docs/design/VISUAL_SPEC.md` from DESIGN §6, INSPIRATIONS and the logo. Per screen (Home, Library, Book
      detail, Reader + sheet, Vault, Stats, Search, Settings placeholder, shell on Android and Windows): spacing,
      sizes, type roles, colours **by token name** (never hex outside the token table), radii, shadows, states.
      Also: the component list with sizes, the logo's own colours and how it sits on `ink`, and the app icon/splash.
- [x] Anything that contradicts DESIGN §6 or is undecided: list it as a question in this ticket (DESIGN wins).
- [x] **Show the owner VISUAL_SPEC.md and get an OK before tickets 202+ use it.**
- [x] `app/CLAUDE.md`: golden rule reworded (approved golden images checked against VISUAL_SPEC) and the
      `package:material_ui` import rule added.

## Acceptance
- VISUAL_SPEC.md covers every screen and component named in DESIGN §5–§6 and the owner has accepted it in the chat.
- `docs/design/mockups/` is no longer referenced as a source of truth (the README there is historical).

## Verify
```bash
ls docs/design/VISUAL_SPEC.md app/assets/brand
```

## Out of scope
- Building components

## Questions for the owner
Answered 2026-12-14, see "Owner answers" in `docs/design/VISUAL_SPEC.md`. Sidebar is fixed (no rail); the rest accepted.
