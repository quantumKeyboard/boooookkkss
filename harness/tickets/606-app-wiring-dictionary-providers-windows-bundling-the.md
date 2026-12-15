---
id: 606
title: "App wiring: dictionary providers, Windows bundling, the real database"
phase: 6
type: feature
status: in-progress
labels: [app, dictionary, windows]
milestone: M6
blocked_by: [602, 603]
features: [F-VOC-01]
modules: [dictionary]
---

# 606 · App wiring: dictionary providers, Windows bundling, the real database

## Goal
The app has a `Dictionary` provider that follows the store's status, and the Windows build carries the database.

## Read first
- docs/modules/dictionary.md 'Install and download'
- app/windows/CMakeLists.txt
- app/lib/features/library/library_providers.dart (provider style)

## Tasks
- [ ] `dictionaryStoreProvider` (app support dir `wordnet/`, bundled path next to the executable), `dictionaryStatusProvider` (stream), `dictionaryProvider` (null until ready; reopens when the status changes), `dictionaryInstallProvider` (starts `install()` and exposes progress). All SQLite stays in the worker isolate.
- [ ] Windows: `app/windows/CMakeLists.txt` installs `app/windows/wordnet/wordnet-3.0.db` (when it exists) and WordNet's licence file into `data/wordnet/`; the build prints a clear warning when the database is missing. Document `dart run tool/build_wordnet_db.dart --download --out app/windows/wordnet/wordnet-3.0.db` in the build notes.
- [ ] Provider tests with a fake store (not installed, downloading, ready; failed).
- [ ] Real-data check (skipped when the database is absent): build the real database, run `flutter build windows`, confirm the bundle contains it and a lookup of 'running' returns `run` (a small Windows integration test).

## Acceptance
- F-VOC-01 step 1 holds in the real app bundle on Windows.

## Verify
```bash
bash scripts/verify.sh --changed
cd app && flutter build windows
```

## Out of scope
- The popup (607).
