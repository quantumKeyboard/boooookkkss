---
id: 620
title: "Settings: Dictionary row"
phase: 6
type: feature
status: in-progress
labels: [app, settings, dictionary]
milestone: M6
blocked_by: [606]
features: [F-VOC-01]
modules: [dictionary]
---

# 620 · Settings: Dictionary row

## Goal
The Settings screen shows the dictionary's state and lets the owner download, retry or remove it.

## Read first
- app/lib/features/settings/
- docs/design/VISUAL_SPEC.md (settings rows)

## Tasks
- [ ] A **Dictionary** row: 'WordNet 3.0 - bundled' (Windows), 'Downloaded - 27 MB' with Remove, or 'Not on this device - Download'; progress and errors inline; the licence line ('WordNet 3.0, (c) Princeton University') shown with a link to the licence text.
- [ ] Widget tests for each status.

## Acceptance
- Widget tests pass.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything else in Settings.
