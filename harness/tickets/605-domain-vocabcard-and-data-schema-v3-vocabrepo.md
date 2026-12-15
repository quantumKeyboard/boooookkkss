---
id: 605
title: "Domain VocabCard and data schema v3: VocabRepo"
phase: 6
type: feature
status: in-progress
labels: [domain, data]
milestone: M6
blocked_by: []
features: [F-VOC-02, F-VOC-04]
modules: [domain, data]
---

# 605 · Domain VocabCard and data schema v3: VocabRepo

## Goal
Saved words persist as cards with their anchored range, sentence and the definition at save time.

## Read first
- docs/modules/dictionary.md 'domain additions', 'data additions'
- docs/modules/data.md 'Phase 4 additions' (how a migration + generated schema test are done)
- packages/data/lib/src/annotations_impl.dart (the pattern to follow)

## Tasks
- [ ] domain: `VocabCard`, `VocabSnapshot`, `VocabSense` (JSON round trip, equality).
- [ ] data: migration v2 -> v3 (`lemma`, `chapter`, `startOffset`, `endOffset`, `prefix`, `suffix` on `vocab`), the generated `schema_v3` test; `VocabRepo` with the exact contract (dedupe rule, tombstone delete, `watchAll`, `watchBook`, `watchLemma`, `watchSavedForms`, `changes`); every write through `OpSink`.
- [ ] Tests in memory: add/dedupe/delete; saved-forms emit on every change; watchLemma orders oldest first; a v2 database with a vocab row migrates and reads `lemma = word.toLowerCase()`.

## Acceptance
- `verify.sh --changed` green incl. the migration test.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Any UI. Phase 8 merge rules.
