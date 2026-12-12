You are the initializer session for boooookkkss. Run this ONCE, interactively, with the owner present.

1. Read `CLAUDE.md`, `docs/DESIGN.md` (skim), `docs/CONTEXT.md`, `harness/README.md`.
2. Check the environment and report a table (tool → version → OK/MISSING):
   `flutter --version`, `flutter doctor -v` (Windows desktop + Android toolchains), `dart --version`, `git --version`,
   `jq --version`, `cmake --version`, `bash --version`, Android NDK presence (`flutter doctor -v` / SDK manager),
   Visual Studio C++ workload (from flutter doctor). Stop and tell the owner exactly what to install if anything is missing.
3. Check plugins/MCP: confirm the Dart MCP server appears in `/mcp`-visible tools, and that the skills
   `tdd`, `to-tickets`, `diagnosing-bugs`, `code-review` are available. Report missing ones with the install command from `harness/README.md`.
4. If not a git repo: `git init -b main` (a `.gitignore` is already included;
   add to it if needed), commit everything: `chore: starter kit`.
5. Run the `setup-matt-pocock-skills` skill and configure: issue tracker = **local markdown in `harness/tickets/`**
   (frontmatter as in existing tickets), domain docs = `docs/CONTEXT.md` + `docs/adr/`. Commit its config.
6. Validate the harness: `jq empty harness/features.json`; `bash -n` every script in `.claude/hooks/`, `scripts/`, `harness/`;
   make a trivial edit to a scratch `.dart` file to see the PostToolUse hook fire, then delete it.
7. Append the first PROGRESS entry ("Initializer: environment OK, harness validated") and commit.
8. Tell the owner: "Run `bash harness/loop.sh` to start Phase 0."
