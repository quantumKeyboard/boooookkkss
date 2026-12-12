---
id: 001
title: "Scaffold the Dart pub workspace, app and package skeletons"
phase: 0
type: chore
status: todo
labels: [setup]
milestone: M0
blocked_by: []
features: [F-SET-01]
modules: [domain, design_system, reader_ffi]
---

# 001 · Scaffold the Dart pub workspace, app and package skeletons

## Goal
A buildable, testable monorepo skeleton matching DESIGN §7.1.

## Read first
- docs/DESIGN.md §7.1
- packages/CLAUDE.md
- app/CLAUDE.md

## Tasks
- [ ] Root `pubspec.yaml` as a pub workspace (`workspace:` listing app and every package).
- [ ] `flutter create --platforms=windows,android --org dev.quantumkeyboard --project-name boooookkkss app` (keep existing app/CLAUDE.md).
- [ ] Create package skeletons with a placeholder test each: `packages/domain` (pure Dart), `packages/design_system` (Flutter), `packages/data`, `packages/indexer`, `packages/dictionary`, `packages/sync`, `packages/recap` (Dart or Flutter as their specs imply). `packages/reader_ffi` is created in ticket 104 — skip it here.
- [ ] Shared strict `analysis_options.yaml` at root (lints: `package:lints/recommended` + strict-casts, strict-inference, strict-raw-types); each package includes it.
- [ ] Add `LICENSE` (AGPL-3.0 full text) and a short root `README.md`.

## Acceptance
- `bash scripts/verify.sh` exits 0 on a clean tree.
- `cd app && flutter build windows --debug` succeeds.
- Every package has at least one passing test.

## Verify
```bash
bash scripts/verify.sh
cd app && flutter build windows --debug
```

## Out of scope
- Any real feature code
- reader_ffi package
- Android build (ticket 004/107)
