---
id: 303
title: "Domain: reader prefs, page-offset table, Book, progress, signature height"
phase: 3
type: feature
status: in-progress
labels: [domain]
milestone: M3
blocked_by: [301]
features: [F-RDR-01, F-RDR-05]
modules: [domain]
---

# 303 · Domain: reader prefs, page-offset table, Book, progress, signature height

## Goal
Implement the Phase 3 domain types (stubs in src/reading.dart) and apply proposal 303.

## Read first
- docs/modules/domain.md (Phase 3 additions)
- harness/proposals/303-layout-signature-height.md
- docs/adr/0009-continuous-layout.md

## Tasks
- [ ] `ReaderPrefs.defaults`, `toJson`/`fromJson` (unknown keys → defaults); tests.
- [ ] `ChapterPages.contentHeight`, `pageForOffset` (binary search; empty pages), `encode`/`decode` (versioned; round-trip property test).
- [ ] Apply proposal 303: `layoutSignature(height:)`, tag `ls2`; update tests; mark the proposal APPLIED.
- [ ] `==`/`hashCode`/`toString` for the new value types.

## Acceptance
- All new domain functions are tested; signature differs when only the height differs.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Repos (T305).
