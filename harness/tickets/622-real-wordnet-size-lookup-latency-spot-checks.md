---
id: 622
title: "Real WordNet: size, lookup latency, spot checks"
phase: 6
type: feature
status: done
labels: [dictionary, perf]
milestone: M6
blocked_by: [602, 606]
features: [F-VOC-01]
modules: [dictionary]
---

# 622 · Real WordNet: size, lookup latency, spot checks

## Goal
The real database is measured and spot-checked, so the budgets in the spec are facts.

## Read first
- docs/modules/dictionary.md 'The WordNet database'

## Tasks
- [x] A test that runs only when the real database exists (path from `BK_WORDNET_DB` or `build/wordnet/`): 40 known words incl. running -> run, ran, mice, better, geese, studies, 'ice cream'; counts of words and synsets (WordNet 3.0: 147,306 words, 117,659 synsets, within a tolerance); `lookup` p50 and p95 over 1,000 random words; `lemmas` for 500 words; size of the `.db` and `.gz` recorded.
- [x] If lookup p95 is over 50 ms or the database over 45 MB, report to the owner before continuing.

## Acceptance
- Numbers recorded in PROGRESS and the spec's size estimates corrected.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything not measured here.
