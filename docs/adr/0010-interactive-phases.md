# ADR 0010 — Interactive phases, two project reviews

**Status:** accepted · 2026-12-14 · supersedes ADR 0008

## Context
ADR 0008 ran each phase with `harness/loop.sh` (one headless session per ticket) and an evaluator review at every
milestone. In Phase 1 the loop drifted: tickets were left blocked, half-finished or uncommitted, and the owner lost
track of what was done.

## Decision
- The owner builds the project in interactive Claude Code chats, **one phase per chat**, each started with that
  phase's prompt in `/prompts.md`. A phase that does not fit one chat continues in a new chat (prompt "Continue").
- Inside a chat, tickets are still done one at a time with the per-ticket routine (TDD, `verify.sh`, one commit,
  `features.json` `passes`, a `PROGRESS.md` entry). There is no per-ticket `reviewer` subagent: the owner dropped
  it, and `.claude/agents/reviewer.md` is deleted.
- Contract changes, product decisions and owner-only items are asked in the chat instead of blocking a ticket.
- **Two project reviews**, not one per milestone: the `evaluator` subagent runs at **M5** (the core reading app:
  reader, library, annotations; covers phases 2–5) and at **M10** (the finished app; covers phases 6–10).
  The other milestones close with the gate (`verify.sh --full`, Windows and Android builds, emulator tests) and the
  owner's checklist in the chat; no review file.
- Removed: `harness/loop.sh`, `harness/models.conf`, `harness/prompts/`, `harness/logs/`, the `/next-ticket`,
  `/new-phase`, `/feedback` and `/milestone-review` commands, the Stop hook (`stop-gate.sh`), `GUIDE.md` and
  `checklist.html`. Kept: tickets (ADR 0007), `features.json`, `PROGRESS.md`, proposals, the git guard and
  post-edit hooks, `verify.sh`, the `evaluator` subagent, `/status`.

## Consequences
The owner is present for every phase, so drift is caught early and decisions are not deferred. Fewer reviews mean
less cost; the risk is that defects from phases 2–4 and 6–9 surface only at M5 and M10. Tests written first, `verify.sh` on every
ticket and the gate at every milestone contain that risk; the owner's checklist at each milestone is the main
human check.
