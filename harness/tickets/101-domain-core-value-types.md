---
id: 101
title: "Domain core value types"
phase: 1
type: feature
status: in-progress
labels: [domain]
milestone: M1
blocked_by: [009]
features: []
modules: [domain]
---

# 101 · Domain core value types

## Goal
The pure-Dart types every engine-facing module shares (docs/modules/domain.md, Phase 1 list).

## Read first
- docs/modules/domain.md
- docs/CONTEXT.md
- docs/DESIGN.md §8

## Tasks
- [x] Implement the Phase 1 types with value equality and `toString`.
- [x] `Anchor` implements `Comparable` (chapter, then offset).
- [x] `layoutSignature(...)` stable hex hash; `partialHash` over size + first/last 64 KB (take bytes as input; IO stays outside domain).
- [x] Property tests for Anchor ordering and signature stability.

## Acceptance
- All types from the spec exist with tests.
- `domain` has no Flutter / dart:io / FFI imports (test that greps imports).

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Annotation, HLC, merge types (later phases)
