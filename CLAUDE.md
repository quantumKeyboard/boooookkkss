# boooookkkss — agent instructions

Personal book reader. **Flutter** (Windows + Android) over **MuPDF** via a C shim. AGPL-3.0.
Read `docs/DESIGN.md` for *what*; `docs/CONTEXT.md` for *words*; `docs/modules/<x>.md` for *contracts*.

## How work happens here
- **Interactive, one phase per chat** (ADR 0010). The owner starts each chat with that phase's prompt from
  `prompts.md`, which also holds the per-ticket routine and how a phase is closed. Project reviews (the `evaluator`
  subagent) happen only at M5 and M10; other milestones close with the gate and the owner's check.
  Tickets: `harness/tickets/NNN-*.md`. Current phase: `harness/CURRENT_PHASE`.
- Within a chat, tickets are done one at a time, in order. Before each: orient (`tail -60 harness/PROGRESS.md`,
  `git log --oneline -15`), read the ticket, then the module spec(s) it names. Read dependency **interfaces**, not
  their implementations. When the context gets heavy, stop at a ticket boundary and hand off to a new chat.
- Work test-first (use the `tdd` skill). Use the `diagnosing-bugs` skill when stuck on a failure.
- Per ticket: `bash scripts/verify.sh` must pass → run the `reviewer` subagent → fix every MUST-FIX →
  commit `T<NNN>: <title>` → set ticket `status: done` → flip `passes` in `harness/features.json` **only**
  for features whose every acceptance step is now verified → append to `harness/PROGRESS.md`.
- Ask the owner (in the chat) for contract changes, product decisions and owner-only items instead of blocking.
- Use subagents (Explore) for broad searches so your context stays small.

## Hard rules
- **Never edit a FINAL contract** unless your ticket explicitly allows that specific edit (`native/libreader/include/libreader.h`, interfaces in FINAL module specs,
  `docs/DESIGN.md`, ADRs). If a contract must change, write `harness/proposals/<ticket>-<slug>.md`,
  set the ticket `status: blocked`, and stop.
- In `harness/features.json` you may change **only** the `passes` field. Never add, remove or reword features.
- Never block the UI isolate with FFI or IO. Never use raw colours/fonts in `app/` — use `design_system`.
- Never `git push`, never rewrite history, never delete fixtures or tickets.
- Don't add a dependency without checking it is the authentic, maintained package (`dependency-vetting` skill)
  and noting it in the ticket's PROGRESS entry.
- Keep secrets out of the repo (R2 keys live in secure storage / a git-ignored `.env.local`).

## Commands
| Task | Command |
|---|---|
| Fast checks (format, analyze, unit tests) | `bash scripts/verify.sh` |
| Only packages you changed | `bash scripts/verify.sh --changed` |
| Native C tests | `bash scripts/verify.sh --native` |
| Everything incl. integration tests | `bash scripts/verify.sh --full` |
| Run app (Windows) | `cd app && flutter run -d windows` |
| Run app (Android) | `cd app && flutter run -d <device-id>` |

## Environment
Windows host, Git Bash shell. Flutter stable, Visual Studio C++ build tools, Android SDK/NDK.
Paths in scripts use forward slashes. The Dart & Flutter MCP server is available — prefer it for analysis and tests.

## Agent skills

### Issue tracker

Local markdown tickets in `harness/tickets/NNN-slug.md` with GitHub-Issue-shaped frontmatter (ADR 0007). See `docs/agents/issue-tracker.md`.

### Triage labels

The seven default supermatt labels, listed in each ticket's frontmatter `labels:`. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: glossary is `docs/CONTEXT.md`, ADRs in `docs/adr/`. See `docs/agents/domain.md`.

### External peers

`auto` mode (Claude adapter on this machine, effort high). See `docs/agents/cross-model.json`.
