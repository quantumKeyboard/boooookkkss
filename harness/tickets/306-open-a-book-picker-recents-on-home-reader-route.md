---
id: 306
title: "Open a book: picker, recents on Home, reader route, continue pill"
phase: 3
type: feature
status: in-progress
labels: [reader, app]
milestone: M3
blocked_by: [302, 305]
features: [F-RDR-05]
modules: [reader, data, reader_ffi]
---

# 306 · Open a book: picker, recents on Home, reader route, continue pill

## Goal
From Home, pick a file and land on the reader route showing its first page; reopen from recents or the pill.

## Read first
- docs/modules/reader.md
- app/CLAUDE.md
- app/lib/shell/

## Tasks
- [ ] Vet and add file_selector and path_provider.
- [ ] `appDatabaseProvider`, `readerEngineProvider` (starts engine, registers fonts via T302's helper).
- [ ] `BookOpener.openFile`: Android copies into app storage `books/<partialHash>.<ext>`; partialHash read off the UI isolate; `ensureOpened`; refuse TXT (T301).
- [ ] Route `/read/:bookId` (full screen, outside the shell); minimal reader screen showing page 1 (single page render is fine; T309 replaces it).
- [ ] Home: 'Open a book…' and a recent-books list (watchRecent); `continueReadingProvider` from the most recent book + its progress; the pill opens it.

## Acceptance
- Widget tests: picking (faked) opens the route; recents list and pill show the last book.
- Manual: open an EPUB on Windows.

## Verify
```bash
bash scripts/verify.sh --changed
cd app && flutter run -d windows
```

## Out of scope
- Scroll view (T309), position (T310).
