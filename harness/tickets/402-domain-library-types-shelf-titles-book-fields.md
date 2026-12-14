---
id: 402
title: "Domain: library types, shelf titles, Book fields"
phase: 4
type: feature
status: todo
labels: [domain]
milestone: M4
blocked_by: []
features: [F-LIB-01]
modules: [domain]
---

# 402 · Domain: library types, shelf titles, Book fields

## Goal
The pure-Dart types of docs/modules/domain.md 'Phase 4 additions'.

## Read first
- docs/modules/domain.md
- packages/domain/lib/src/reading.dart

## Tasks
- [ ] Tests first, then: Book gains shelfPath, coverPath, dominantColor, hasTextLayer (optional named params, Phase 3 call sites keep compiling; copyWith if Book has one).
- [ ] RootKind, WatchedRoot, BookPresence, ShelfKey, LibraryEntry, Collection, Tag, ShelfCount, IndexedFile, IndexedBook (value equality, hashCode).
- [ ] shelfTitles (parent path joined with ' / ', ancestors added until unique; root-level shelf = root displayName) and compareShelfTitles, property-tested for uniqueness and order totality.
- [ ] Export from domain.dart.

## Acceptance
- domain tests green; no dart:io, no Flutter in domain.

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Persistence (T403).
