---
id: 705
title: "Domain: day keys, streak, heatmap and the stats summary"
phase: 7
type: feature
status: in-progress
labels: [domain, stats]
milestone: M7
blocked_by: [701]
features: [F-STA-03]
modules: [stats, domain]
---

# 705 · Domain: day keys, streak, heatmap and the stats summary

## Goal
All Stats page numbers as one pure function of sessions, finished-book percents and 'now'.

## Read first
- docs/modules/stats.md 'Definitions' (Streak, Heatmap, Time per book, Time this week) and `computeStats`

## Tasks
- [ ] `DayKey` (local calendar date, comparable, `DayKey.of`, `addDays` safe across DST), constants `standardPageChars`, `streakMinSeconds`.
- [ ] `computeStats`: current and longest streak (today counts only at >= 5 min, else counted back from yesterday), time this week (Monday start), books finished (>= 98 %), pages per hour over the last 30 days (null with no active time), heatmap of 53 weeks with levels 0-4, time per book (top 8).
- [ ] Table tests with fixed dates: streak across month and year ends and a DST change, a missed day, today below the threshold, week start on Monday vs Sunday `now`, heatmap level edges (14:59 vs 15:00 min), sessions of two devices on one day add up, deleted ignored, empty input.

## Acceptance
- `computeStats` is deterministic and covers every number on the page.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Drawing anything (711-713).
