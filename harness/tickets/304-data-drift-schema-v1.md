---
id: 304
title: "data: drift schema v1"
phase: 3
type: feature
status: in-progress
labels: [data]
milestone: M3
blocked_by: [303]
features: [F-RDR-05]
modules: [data]
---

# 304 · data: drift schema v1

## Goal
The whole DESIGN §11 schema in drift, opened on a background isolate.

## Read first
- docs/modules/data.md
- docs/DESIGN.md §11

## Tasks
- [ ] Vet and add drift, drift_flutter, drift_dev, build_runner, uuid (dependency-vetting skill; owner approved 2026-12-14).
- [ ] Tables of §11 (schema version 1), `AppDatabase.open/inMemory/close`; device id in `sync_state` (UUIDv4 on first open).
- [ ] Schema dump (`drift_schemas/`) + a schema verification test.

## Acceptance
- Opening an in-memory and a file database works; schema test passes.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Repos (T305).
