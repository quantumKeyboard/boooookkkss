# ADR 0002 — MuPDF engine, AGPL-3.0

**Status:** accepted · 2026-12-12

## Context
Need PDF + EPUB + MOBI + FB2 + XPS + CBZ with reflowable layout. Building our own EPUB layout engine would take months.

## Decision
Use MuPDF (pinned release, git submodule) and license the project AGPL-3.0.

## Consequences
- One engine covers almost every format; reflow via `fz_layout_document`; user CSS for fonts/themes.
- iOS App Store is out (AGPL conflict) — accepted; Android + Windows only.
- Format verification results for the pinned version are recorded below in Phase 1.

## Format verification (fill in during Phase 1)
| Format | Opens | Text extract | Notes |
|---|---|---|---|
| PDF | | | |
| EPUB | | | |
| MOBI | | | |
| FB2 | | | |
| XPS | | | |
| CBZ | | | |
| TXT | | | |
