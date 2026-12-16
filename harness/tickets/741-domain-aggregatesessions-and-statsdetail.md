---
id: 741
title: "Domain: aggregateSessions and StatsDetail"
phase: 7
type: feature
status: done
labels: [polish, domain]
milestone: M7d
blocked_by: [740]
features: [F-STA-04]
modules: [domain, stats]
---

# 741 · Domain: aggregateSessions and StatsDetail

## Goal
A new `stats_detail.dart`: days, weeks, months, hour-of-day, weekday, records, words, goal days in one pass; `StatsSummary` untouched.

## Read first
- harness/proposals/716-reader-delete-stats-plan.md (the section named in each ticket)
- Plan Area 3
- docs/modules/stats.md

## Tasks
- [x] Table tests incl. DST and midnight and week start Monday; a 20,000-session performance test under 20 ms.
- [x] Additive 'Extra stats' addendum in `docs/modules/stats.md`.

## Acceptance
- One pass, tested at 20k sessions.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not in Tasks. Owner-approved additive contract edits are limited to the ones named in Tasks.
