---
id: 002
title: "Build the fixtures corpus"
phase: 0
type: chore
status: in-progress
labels: [setup, tests]
milestone: M0
blocked_by: [001]
features: [F-SET-03]
modules: []
---

# 002 · Build the fixtures corpus

## Goal
Small public-domain books in every format so native and Dart tests have real inputs.

## Read first
- fixtures/README.md
- docs/DESIGN.md §3

## Tasks
- [ ] Download DRM-free public-domain EPUBs from Project Gutenberg or Standard Ebooks (one long novel, one short book with a rich TOC). Use `curl -fL -o fixtures/<name>`.
- [ ] Text PDF: download a public-domain PDF (or generate one from the EPUB text with a script) with an outline.
- [ ] Scanned PDF: generate an image-only PDF (render text to images, embed as pages) so `has_text_layer == 0`.
- [ ] CBZ: zip 5 generated images. FB2 and MOBI: Gutenberg offers some books in these formats; otherwise note as unavailable in SOURCES.md.
- [ ] Add one deliberately corrupt file (`corrupt.epub`, truncated) and one password-protected PDF.
- [ ] Write `fixtures/SOURCES.md` (file → source URL / generator script → licence) and `fixtures/expected.json` (format, has_text_layer, a known phrase per text file).

## Acceptance
- All files from F-SET-03 present, each < 5 MB.
- `fixtures/expected.json` exists and is valid JSON.
- Generator scripts (if any) live in `tool/` and are re-runnable.

## Verify
```bash
ls -la fixtures && jq . fixtures/expected.json
```

## Out of scope
- Copyrighted material of any kind

## Resolution
Owner fixed the allow rules; a later worker ran `fetch_fixtures.sh`, `make_fixtures.py generate|corrupt|check` (all OK). One fix:
the Pride and Prejudice EPUB uses a drop cap, so the expected phrase in `expected.json` starts at "is a truth universally…".
