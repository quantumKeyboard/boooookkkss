---
id: 501
title: "Domain: annotation types, range context and re-anchoring"
phase: 5
type: feature
status: todo
labels: [domain, annotations]
milestone: M5
blocked_by: []
features: [F-ANN-01, F-ANN-02]
modules: [annotations, domain]
---

# 501 · Domain: annotation types, range context and re-anchoring

## Goal
Add `AnnotationKind`, `HighlightColor`, `Annotation`, `rangeWithContext`, `reanchor` and `quoteMatches` to `packages/domain` as the spec says.

## Read first
- docs/modules/annotations.md 'Anchors', 'domain additions'
- docs/adr/0004-text-anchors.md
- packages/domain/lib/src/text_range.dart, anchor.dart

## Tasks
- [ ] Tests first: context capture at chapter edges and for long quotes (1,000 cap), bookmark quote (64 after the point).
- [ ] `reanchor`: exact position kept; quote moved anywhere in a random text is found (property test); several candidates → prefix/suffix and distance decide; missing → null; whitespace differences tolerated.
- [ ] `Annotation.covers` across chapters; `isPoint`.

## Acceptance
- `dart test` in packages/domain covers every function above, including a property test with random texts and moves.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Reading chapter text (the app does that).
