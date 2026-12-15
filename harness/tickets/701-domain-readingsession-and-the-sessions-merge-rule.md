---
id: 701
title: "Domain: ReadingSession and the sessions merge rule"
phase: 7
type: feature
status: in-progress
labels: [domain, stats]
milestone: M7
blocked_by: []
features: [F-STA-01]
modules: [stats, domain]
---

# 701 · Domain: ReadingSession and the sessions merge rule

## Goal
A session value type and the pure merge rule Phase 8 will use, so stats rows merge cleanly across devices.

## Read first
- docs/modules/stats.md 'Sync-readiness' and 'domain additions'
- packages/domain/lib/src/vocab.dart (style of a recent type)

## Tasks
- [ ] `ReadingSession` (immutable, `copyWith`, value equality, `activeSeconds <= endedAt - startedAt` is NOT enforced) in `packages/domain/lib/src/stats.dart`, exported.
- [ ] `mergeSessions(a, b)`: union by id; same id keeps the larger `(activeSeconds, endedAt)`; a tombstone wins; result sorted by `startedAt` desc then id (deterministic).
- [ ] Property tests (random lists): commutative, associative, idempotent; a tombstone is never undone; a smaller row never replaces a larger.

## Acceptance
- Tests pass; `mergeSessions` is a pure function with the three algebraic properties.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Anything about devices, ops or the database (706).
