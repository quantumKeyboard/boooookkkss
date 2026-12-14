---
id: 318
title: "Delete the dev engine probe"
phase: 3
type: chore
status: todo
labels: [app]
milestone: M3
blocked_by: [317]
features: []
modules: [reader]
---

# 318 · Delete the dev engine probe

## Goal
The reader replaces the Phase 1 probe.

## Read first
- app/lib/main.dart
- app/lib/shell/router.dart

## Tasks
- [ ] Delete app/lib/dev/, its route and Home button, app/assets/dev_fixtures/ (+ pubspec entry), app/test/dev/, app/integration_test/engine_probe_test.dart.
- [ ] Move anything the reader tests still need from them first.

## Acceptance
- No reference to the probe remains; verify --full green.

## Verify
```bash
bash scripts/verify.sh --full
```

## Out of scope
- Anything not in Tasks.
