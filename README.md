# boooookkkss

A calm, fast personal book reader for Windows and Android. Flutter over MuPDF. AGPL-3.0.

**Start here:** open `checklist.html` in a browser and follow it top to bottom.

| You want… | Go to |
|---|---|
| What we're building | `docs/DESIGN.md` |
| Words we use | `docs/CONTEXT.md` |
| Why decisions were made | `docs/adr/` |
| Module contracts | `docs/modules/` |
| Intro to harnesses, loops and models | `GUIDE.md` |
| How the AI build loop works | `harness/README.md` |
| Agent rules | `CLAUDE.md` (+ scoped ones in `app/`, `packages/`, `native/libreader/`) |

Quick loop:
```bash
claude                      # first time only: paste harness/prompts/initializer.md
bash harness/loop.sh        # runs tickets until the next milestone
claude                      # /milestone-review → test → /feedback "…" or /new-phase
```

## Workspace
Dart pub workspace (see `pubspec.yaml`): `app/` plus `packages/*`. Run `flutter pub get` at the root, then `bash scripts/verify.sh`.

## Licence
AGPL-3.0 — see `LICENSE`.
