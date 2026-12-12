# ADR 0007 — Local Markdown tickets (GitHub Issues-compatible)

**Status:** accepted · 2026-12-12

## Decision
Tickets live in `harness/tickets/NNN-slug.md` with YAML frontmatter shaped like a GitHub issue
(`title`, `labels`, `milestone`, `blocked_by`, `status`). Features live in `harness/features.json`.

## Why
Everything stays in the repo and in every agent's reach; no network/API dependency for the loop.

## Migration path (for team-style practice later)
Frontmatter maps 1:1 to GitHub Issues: `labels` → labels, `milestone` → milestone, `blocked_by` → "blocked by #N".
`harness/scripts/tickets_to_github.sh` (written when needed) can create issues with `gh issue create`.
Matt Pocock's `/setup-matt-pocock-skills` can then be re-run to point the skills at GitHub Issues.
