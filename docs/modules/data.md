# Module: data  — DRAFT (finalise at Phase 3 kickoff)

**Path:** `packages/data/` · **Depends on:** domain

drift database with the schema in DESIGN §11, repositories exposing streams:
`BooksRepo`, `ProgressRepo`, `AnnotationsRepo`, `SessionsRepo`, `VocabRepo`, `RecapRepo`, `SettingsRepo`, `LayoutCacheRepo`.
Every write to a synced table also appends an `Op` (Phase 8 wires the op log; before that the hook is a no-op).
Migrations tested with drift's schema verification.
