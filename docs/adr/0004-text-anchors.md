# ADR 0004 — Text anchors for all positions

**Status:** accepted · 2026-12-12

## Decision
Every position (progress, highlight, note, bookmark, session, recap cut-off) is a text anchor
`(chapter, offset)` + optional quote/prefix/suffix. Never page numbers.

## Why
Layouts differ per device and per font size; anchors survive both and sync cleanly.
Proof of near-optimality in DESIGN §8.2. Page offsets are a device-local cache keyed by layout signature.
