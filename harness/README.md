# The build harness

> **2026-12-14: the loop is retired.** The project is now built in interactive chats, one phase per chat: see
> `prompts.md` at the repo root. `loop.sh`, `prompts/worker.md` and `models.conf` stay for reference; tickets,
> `features.json`, `PROGRESS.md`, hooks, the reviewer and the evaluator are all still used.

```
OUTER LOOP  per milestone  · owner      /milestone-review → evaluator → owner checklist → /feedback or /new-phase
MIDDLE LOOP per ticket     · loop.sh    fresh `claude -p` session: orient → pick ticket → TDD → verify → reviewer → commit → log
INNER LOOP  per change     · hooks      PostToolUse: format+analyze · Stop: verify --changed must pass · PreToolUse: git guard
```

## Files
| Path | Role |
|---|---|
| `CURRENT_PHASE` | Phase number the loop works on |
| `features.json` | Every user-visible feature + acceptance steps. Agents flip only `passes`. |
| `tickets/NNN-*.md` | One unit of work = one session. GitHub-Issue-shaped frontmatter (ADR 0007). |
| `PROGRESS.md` | Append-only session log — the memory between fresh sessions |
| `prompts/worker.md` | What every loop session does |
| `prompts/initializer.md` | One-time interactive setup session |
| `loop.sh` | Runs worker sessions until MILESTONE / BLOCKED ×2 / max iterations |
| `models.conf` | Default model per phase (override with `MODEL=…`) |
| `reviews/M<n>.md` | Evaluator reports |
| `proposals/` | Contract-change proposals from agents (owner decides) |
| `logs/` | Loop transcripts (git-ignored) |

## Ticket frontmatter
```yaml
---
id: 106
title: Tracer bullet — show page 1 of an EPUB and a PDF on Windows
phase: 1
type: feature            # feature | spike | chore | milestone | feedback
status: todo             # todo | in-progress | blocked | done
labels: [engine, windows]
milestone: M1
blocked_by: [105]
features: [F-ENG-04]
modules: [reader_ffi, libreader]
---
```
Body sections: **Goal**, **Read first**, **Tasks**, **Acceptance**, **Verify**, **Out of scope**, (**Needs owner**).

## Install (once)
```bash
# Claude Code plugins
claude plugin marketplace add flutter/agent-plugins
claude plugin install dart-flutter@dart-flutter
claude plugin install mattpocock-skills
claude plugin install ralph-loop          # optional: in-session retry loop for one stubborn ticket
```
Ralph usage (optional, inside an interactive session, for a single hard ticket):
`/ralph-loop "Finish ticket 011 per harness/prompts/worker.md" --completion-promise "LOOP_STATUS: CONTINUE" --max-iterations 8`

## Daily use
```bash
bash harness/loop.sh              # runs until milestone or a block
claude                            # then: /status, /milestone-review, /feedback "...", /new-phase
```
If the loop stops with BLOCKED: read the blocked ticket's "Needs owner" section or `harness/proposals/`, resolve, set the ticket back to `todo`, rerun.

## Switching to GitHub Issues later
Frontmatter maps 1:1 (labels, milestone, blocked_by → "Blocked by #N"). Create issues with `gh issue create`, then re-run
`/setup-matt-pocock-skills` choosing GitHub. Keep `features.json` in the repo either way.
