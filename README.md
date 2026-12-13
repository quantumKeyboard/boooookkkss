# boooookkkss

A calm, fast personal book reader for Windows and Android. Flutter over MuPDF. AGPL-3.0.

**Start here:** `prompts.md`. Each phase has a prompt to paste into a fresh Claude Code chat.

| You want… | Go to |
|---|---|
| What we're building | `docs/DESIGN.md` |
| Words we use | `docs/CONTEXT.md` |
| Why decisions were made | `docs/adr/` |
| Module contracts | `docs/modules/` |
| The prompt for the next phase | `prompts.md` |
| Tickets, features, progress log | `harness/` (see `harness/README.md`) |
| Things only you can do | `harness/reviews/OWNER_TODO.md` |
| Agent rules | `CLAUDE.md` (+ scoped ones in `app/`, `packages/`, `native/libreader/`) |

## Workspace
Dart pub workspace (see `pubspec.yaml`): `app/` plus `packages/*`. Run `flutter pub get` at the root, then `bash scripts/verify.sh`.

## Licence
AGPL-3.0 — see `LICENSE`.
