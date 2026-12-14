---
id: 503
title: "One-chapter fixture and chapter-text cache measurement"
phase: 5
type: spike
status: todo
labels: [native, annotations]
milestone: M5
blocked_by: []
features: [F-ANN-02]
modules: [libreader, annotations]
---

# 503 · One-chapter fixture and chapter-text cache measurement

## Goal
Phase 5 note 2: measure what the count-capped chapter-text cache costs on a one-chapter book, and give the owner the numbers for an MB cap.

## Read first
- docs/modules/libreader.md 'Text'
- native/libreader/src/lr_text.c
- native/libreader/tests/lr_bench.c

## Tasks
- [ ] Generate `fixtures/one-chapter.epub` (Pride and Prejudice's chapters joined into one XHTML) with `tool/make_fixtures.py`; add it to `expected.json`.
- [ ] Measure (Release bench, Windows): chapter-text build time and bytes per cached chapter; first `pageText` per layout (counting pass) at 3 sizes; how long the doc mutex is held.
- [ ] Write the numbers and a recommended MB cap into PROGRESS and `harness/reviews/OWNER_TODO.md` as a decision for the owner.

## Acceptance
- Numbers recorded; owner decision listed. No libreader behaviour change in this ticket (libreader.md is FINAL).

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Implementing the cap (ticket 516, after the owner decides).
