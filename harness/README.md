# harness/ — the project's memory

The project is built in interactive Claude Code chats, one phase per chat (ADR 0010). Start each chat with that
phase's prompt in `/prompts.md`. This folder is what lets a fresh chat pick up where the last one stopped.

| Path | Role |
|---|---|
| `CURRENT_PHASE` | The phase being built. Incremented when the owner accepts a milestone. |
| `features.json` | Every user-visible feature with acceptance steps. Only `passes` may change (checked by `scripts/verify.sh`). |
| `tickets/NNN-*.md` | One unit of work each, numbered by phase (phase N → N01–N99, milestone N99). GitHub-Issue-shaped frontmatter (ADR 0007). |
| `PROGRESS.md` | Append-only log: one entry per ticket and per milestone. Read its tail at the start of every chat. |
| `proposals/` | Contract-change proposals. The owner approves them in the chat; applied ones say `APPLIED`. |
| `reviews/` | `OWNER_TODO.md` (things only the owner can do), M0/M1 history, and the two project reviews (M5, M10). |

## Ticket frontmatter
```yaml
---
id: 301
title: Reader screen shows tiles for the current page
phase: 3
type: feature            # feature | spike | chore | milestone | feedback
status: todo             # todo | in-progress | blocked | done
labels: [reader]
milestone: M3
blocked_by: [299]
features: [F-RDR-01]
modules: [reader, reader_ffi]
---
```
Body sections: **Goal**, **Read first**, **Tasks**, **Acceptance**, **Verify**, **Out of scope**, (**Needs owner**).

## Guards that still run (`.claude/settings.json`)
- `PreToolUse` → `.claude/hooks/git-guard.sh`: blocks push, hard reset, clean, rebase, amend, `--no-verify` and
  recursive deletes of protected paths. Note: it matches text, so a command whose text mentions those (a commit
  message, a heredoc) is blocked too. Put such text in a file.
- `PostToolUse` → `.claude/hooks/post-edit.sh`: formats and analyses edited Dart files; rejects non-`passes` edits to
  `features.json`.
- `bash tool/harness_selftest.sh` tests both hooks; `verify.sh` runs it when `.claude/`, `harness/` or the self-test change.
