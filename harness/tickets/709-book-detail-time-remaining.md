---
id: 709
title: "Book detail: time remaining"
phase: 7
type: feature
status: in-progress
labels: [app, stats, detail]
milestone: M7
blocked_by: [704, 707, 708]
features: [F-STA-02]
modules: [stats, library]
---

# 709 · Book detail: time remaining

## Goal
Book detail shows 'X h Y min remaining · based on N reading sessions'.

## Read first
- docs/modules/stats.md 'Providers', 'Book detail'
- app/lib/features/detail/book_detail_screen.dart

## Tasks
- [ ] `readingSpeedProvider(bookId)` and `bookRemainingProvider(bookId)` from `sessionsProvider`, `chapterLengthsProvider` and the saved progress anchor; text formatting helper (h/min rules, 'Less than a minute', singular 'session').
- [ ] Replace the caption; keep the old line when no estimate. Widget tests: no sessions, 1 session, many, a book without text, finished book (0 remaining).

## Acceptance
- Detail shows the line for a book with sessions and the old caption otherwise.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- The sessions sheet (710).
