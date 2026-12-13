---
id: 299
title: "Milestone M2 — design system and shell look right"
phase: 2
type: milestone
status: todo
labels: [milestone]
milestone: M2
blocked_by: [201, 202, 203, 204, 205, 206, 207]
features: []
modules: []
---

# 299 · Milestone M2 — design system and shell look right

## Goal
Owner gate for Phase 2.

## Acceptance
- Gate green (no evaluator at M2; ADR 0010): `bash scripts/verify.sh --full`, `cd app && flutter build windows`,
  `cd app && flutter build apk --debug`, app integration tests on the emulator.
- Owner looks at the component gallery and the shell on Windows and Android, compares them with
  `docs/design/VISUAL_SPEC.md` (there are no mockups), and accepts in the chat.

## Verify
See prompts.md, "Closing a phase".
