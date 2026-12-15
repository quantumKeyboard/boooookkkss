---
id: 603
title: "DictionaryStore: bundled copy, download with checksum, status"
phase: 6
type: feature
status: in-progress
labels: [dictionary, android]
milestone: M6
blocked_by: [601]
features: [F-VOC-01]
modules: [dictionary]
---

# 603 · DictionaryStore: bundled copy, download with checksum, status

## Goal
The app can find the database (installed, Windows-bundled) or download it, and never opens a file whose checksum does not match.

## Read first
- docs/modules/dictionary.md 'Install and download'

## Tasks
- [ ] `DictionaryStore`, `DictionaryStatus`, `DictionaryDownloadFailed`, `WordNetManifest` (url, sha256, size; placeholder values until the owner uploads) as in the spec. The store takes its directories and an `HttpClient` factory as arguments (no `path_provider` in the package).
- [ ] `install()` streams to `.part` with progress, verifies sha256 of the `.gz`, gunzips to `.db.part`, opens it and reads `meta`, renames; cleans up on every failure; a second `install()` while one runs joins it; `remove()` deletes only the downloaded copy.
- [ ] Tests against a local `HttpServer`: good file, wrong bytes (checksum failure, nothing left, status `failed`), truncated download, 404, progress events, restart after failure; bundled path wins over a missing installed copy; a corrupt installed file is ignored and re-downloaded.

## Acceptance
- F-VOC-01 step 2 holds in tests: download, verify, install; a bad checksum installs nothing.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- The real URL and checksum (OWNER_TODO: upload the .gz as a GitHub Release asset; a later chore fills the constant). UI (607).

## Needs owner
- Upload `build/wordnet/wordnet-3.0.db.gz` as a release asset of github.com/quantumKeyboard/boooookkkss and tell the session its URL; the session then fills `WordNetManifest` (the sha256 comes from the build script's output).
