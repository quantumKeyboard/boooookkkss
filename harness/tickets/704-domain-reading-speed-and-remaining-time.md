---
id: 704
title: "Domain: reading speed and remaining time"
phase: 7
type: feature
status: in-progress
labels: [domain, stats]
milestone: M7
blocked_by: [701]
features: [F-STA-02]
modules: [stats, domain]
---

# 704 · Domain: reading speed and remaining time

## Goal
From sessions to a speed, and from a speed to 'X h Y min remaining'.

## Read first
- docs/modules/stats.md 'Reading speed', 'Time remaining'

## Tasks
- [ ] `ReadingSpeed`, `SpeedScope`, `estimateSpeed(bookId, sessions)`: last 10 qualifying sessions of the book (active >= 60 s, charsRead > 0, not deleted) when they total >= 10 min active, else the last 20 qualifying sessions of all books under the same minimum, else null.
- [ ] `remainingTime(remainingChars, speed)`: null without speed, `Duration.zero` for 0 chars, rounds up to whole minutes.
- [ ] Tests: book scope wins when enough; falls back to global; below the minimum -> null; outlier session cannot dominate (charsRead already clamped, check a fast one); `sessions` counts those used; deleted ignored; remaining for 0, 1, 59 s, 61 s and 5 h.

## Acceptance
- The label inputs (time, N) are correct for book, global and no-data cases.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Formatting the text (709).
