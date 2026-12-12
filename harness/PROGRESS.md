# Progress log

Append-only. Newest at the bottom. One entry per session (format in `harness/prompts/worker.md`).

## 2026-12-12 · Planning (claude.ai)
- Did: settled product, architecture, design, sync, recap and build system; produced this starter kit.
- Next session should know: start with `harness/prompts/initializer.md` interactively, then `bash harness/loop.sh`.

## 2026-12-12 · Initializer: environment OK, harness validated
- Did: checked toolchain; first commit `chore: starter kit` (empty `master` renamed to `main`); configured supermatt skills
  (`docs/agents/*`: tickets in `harness/tickets/`, glossary `docs/CONTEXT.md`, ADRs `docs/adr/`, default triage labels,
  peers `auto`) + `## Agent skills` in CLAUDE.md; added `.gitattributes` (LF everywhere — global `core.autocrlf=true` would otherwise
  CRLF the `.sh` files).
- Verified: Flutter 3.50.3 / Dart 3.14.3 stable, git 2.54, jq 1.8.2, cmake 4.4.4, bash 5.3; VS Build Tools 2022 + Win SDK 10.0.26100;
  Android SDK 37 with NDK 27.1.12297006 and 28.2.13676358, SDK cmake 3.22.1. `jq empty harness/features.json` (52 features);
  `bash -n` on all hooks/scripts/loop.sh; git-guard blocks `git push`; PostToolUse hook reported an analyzer error on a scratch
  `.dart` file and passed silently once fixed (file deleted); `verify.sh --changed` green on empty workspace.
- Decisions: Matt Pocock skills come from the `supermatt` plugin (synced from claude.ai), so the setup skill is
  `setup-supermatt-skills`; `to-tickets` and the setup skill are user-invoked only (`disable-model-invocation`).
- Next session should know: Android toolchain is not ready yet: `cmdline-tools` missing, licenses unaccepted, and `java` on PATH
  is 1.8 (a JBR 17 exists at `~/.jdks/jbr-17.0.14`). Matters for ticket 004 / Phase 1 Android, not for Windows work.
  `ninja` is not on PATH (VS ships one under BuildTools/Common7/IDE/CommonExtensions/Microsoft/CMake/Ninja); `clang-format`
  not installed, so the post-edit hook skips C formatting.
