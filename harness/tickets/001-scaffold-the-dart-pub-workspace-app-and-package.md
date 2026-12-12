---
id: 001
title: "Scaffold the Dart pub workspace, app and package skeletons"
phase: 0
type: chore
status: done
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
- [x] Root `pubspec.yaml` as a pub workspace (`workspace:` listing app and every package).
- [x] `flutter create --platforms=windows,android --org dev.quantumkeyboard --project-name boooookkkss app` (keep existing app/CLAUDE.md).
- [x] Create package skeletons with a placeholder test each: `packages/domain` (pure Dart), `packages/design_system` (Flutter), `packages/data`, `packages/indexer`, `packages/dictionary`, `packages/sync`, `packages/recap` (Dart or Flutter as their specs imply). `packages/reader_ffi` is created in ticket 104 — skip it here.
- [x] Shared strict `analysis_options.yaml` at root (lints: `package:lints/recommended` + strict-casts, strict-inference, strict-raw-types); each package includes it.
- [x] Add `LICENSE` (AGPL-3.0 full text) — added by owner (commit a7f600b, 661 lines); short root `README.md` section done.

## Acceptance
- `bash scripts/verify.sh` exits 0 on a clean tree.
- `cd app && flutter build windows --debug` succeeds.
- Every package has at least one passing test.

## Verify
```bash
bash scripts/verify.sh
cd app && flutter build windows --debug
```

## Needs owner
Only the `LICENSE` file remains. This session had no network access (curl and `gh api` need approval), and a licence's
legal text must be verbatim, so it was not reproduced from memory. Run once from the repo root:
```bash
curl -fsSL https://www.gnu.org/licenses/agpl-3.0.txt -o LICENSE
```
then set this ticket's `status: todo`. The next session only needs to confirm `LICENSE` exists, tick the task, re-run
`bash scripts/verify.sh`, and close out (flip `F-SET-01` then). Everything else — workspace, app, 7 package skeletons,
strict lints, README, `verify.sh` green, `flutter build windows --debug` OK — is committed on `main` as `T001: …`.

## Out of scope
- Any real feature code
- reader_ffi package
- Android build (ticket 004/107)
