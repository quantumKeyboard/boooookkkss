---
id: 727
title: "Data: BooksRepo.remove and the indexer tombstone rule"
phase: 7
type: feature
status: in-progress
labels: [polish, data]
milestone: M7b
blocked_by: [726]
features: [F-LIB-07]
modules: [data, library]
---

# 727 · Data: BooksRepo.remove and the indexer tombstone rule

## Goal
`BooksRepo.remove(bookId, {alsoNotes})` tombstones the book, links and derived rows; the indexer and `touchFile` no longer clear `deleted`; `ensureOpened` is the only un-tombstone.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan D4, risk 1
- docs/modules/data.md
- docs/modules/library.md

## Tasks
- [ ] Tests first: tombstoned book hidden from `watchEntries`/`watchShelves`; a rescan with the real fixtures does not resurrect it; `ensureOpened` does; layout cache and chapter lengths rows removed; collection/tag links tombstoned; annotations/sessions kept or tombstoned by the flag.
- [ ] Additive notes in `docs/modules/data.md` and `docs/modules/library.md` (owner approved).

## Acceptance
- Rescan never resurrects a removed book.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
