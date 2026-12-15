---
id: 614
title: "Migrate flat exports into Books/"
phase: 6
type: feature
status: todo
labels: [app, annotations]
milestone: M6
blocked_by: [612, 613]
features: [F-VOC-05]
modules: [annotations]
---

# 614 · Migrate flat exports into Books/

## Goal
Existing flat `<title>.md` exports move into `Books/` once, without touching anything that is not ours.

## Read first
- docs/modules/dictionary.md 'The notes folder' (Migration)

## Tasks
- [ ] `NotesMigration.run(target)`: lists `*.md` in the folder root, reads each, keeps those whose frontmatter has a `book_id` of a library book; exports that book into `Books/` (normal exporter); only after that succeeds deletes the flat file; sets `notes.layoutVersion = 2`. Idempotent; a failure leaves the flat file and shows a message once.
- [ ] Runs the first time the folder is used with the new layout (at start when a folder is set and the version is below 2).
- [ ] Tests on a temp directory and the fake target: our file moves; a file without `book_id` or with an unknown one stays; a failing write keeps the original; a second run changes nothing; non-.md files and folders untouched.

## Acceptance
- Tests pass on the directory and fake targets; the emulator run of T613's test also exercises it.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Vocabulary files (619).
