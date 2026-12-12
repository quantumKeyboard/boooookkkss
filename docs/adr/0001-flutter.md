# ADR 0001 — Flutter for UI (Windows + Android)

**Status:** accepted · 2026-12-12

## Context
Started as Rust + Slint (desktop only). Scope grew to mobile + desktop, and the design needs fine visual control
(hero gradients, custom shelves, shaders possible later).

## Decision
Flutter (Dart) for all UI. Native rendering engine stays in C (MuPDF) behind a thin shim.

## Consequences
- One codebase for Windows + Android; excellent visual control; Impeller.
- Higher memory than Rust/Slint → strict MB-capped caches and tile rendering (DESIGN §7.2).
- Dart is close to Java, the owner's strongest language.
