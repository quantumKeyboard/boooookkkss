---
id: 717
title: "Mouse navigation: right click next page"
phase: 7
type: feature
status: in-progress
labels: [polish, reader]
milestone: M7a
blocked_by: [716]
features: [F-RDR-07]
modules: [reader]
---

# 717 · Mouse navigation: right click next page

## Goal
On a mouse, right click = next page, Shift+right click or the Back button = previous page, left click toggles the chrome anywhere. Touch, stylus and trackpad-tap keep the thirds.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan A1, Q7
- docs/modules/reader.md

## Tasks
- [ ] Widget tests with mouse `TestPointer` and `kSecondaryButton` in scroll and paged modes (next, Shift = previous, left click toggles chrome even in the side thirds, right click never clears a selection).
- [ ] Implement `onSecondaryTapUp` and a `Listener` branch for `kBackMouseButton`/`kForwardMouseButton`.
- [ ] Check no context menu or `SelectionArea` swallows the secondary button.

## Acceptance
- Windows mouse behaves as stated; touch tests unchanged.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.

## Needs owner
- Check right click on the laptop's touchpad (two-finger tap) and a mouse.
