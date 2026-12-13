---
id: 106
title: "Tracer bullet: show page 1 of an EPUB and a PDF on Windows"
phase: 1
type: feature
status: in-progress
labels: [app, windows]
milestone: M1
blocked_by: [105]
features: [F-ENG-04]
modules: [reader_ffi]
---

# 106 · Tracer bullet: show page 1 of an EPUB and a PDF on Windows

## Goal
The thinnest end-to-end slice: app opens a fixture and shows page 1.

## Read first
- docs/modules/reader_ffi.md
- app/CLAUDE.md

## Tasks
- [ ] Temporary `app/lib/dev/engine_probe_screen.dart` (dev-only route): pick fixture → open → layout (EPUB at 400×600 pt, 16 pt) → render page 1 as tiles → show.
- [ ] `app/integration_test/engine_probe_test.dart` for EPUB + PDF on Windows.

## Acceptance
- Integration test passes on Windows.

## Verify
```bash
cd app && flutter test integration_test/engine_probe_test.dart -d windows
```

## Out of scope
- Real reader UI (Phase 3)
- Design system styling
