---
id: 616
title: "Book detail: Vocab from this book"
phase: 6
type: feature
status: todo
labels: [app, detail, vault]
milestone: M6
blocked_by: [615]
features: [F-VOC-04]
modules: [library]
---

# 616 · Book detail: Vocab from this book

## Goal
The dim 'Vocab from this book' row on the book detail screen becomes active.

## Read first
- app/lib/features/detail/book_detail_screen.dart (row at the end of the link rows)
- docs/design/VISUAL_SPEC.md section 5.3

## Tasks
- [ ] The row shows a count and opens the Vault's Words section filtered to this book (a route parameter / filter provider); it is dim only when the book has no saved words.
- [ ] Update the detail goldens (only that row changes) and say so in PROGRESS; widget test: the row opens the filtered list.

## Acceptance
- Detail goldens updated and approved; the filter test passes.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything else on the detail screen.
