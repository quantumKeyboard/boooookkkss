---
id: 112
title: "Harness hardening: guard bypasses, features.json check in verify, fixture integrity"
phase: 1
type: chore
status: todo
labels: [harness, enhancement]
milestone: M1
blocked_by: []
features: []
modules: []
---

# 112 · Harness hardening: guard bypasses, features.json check in verify, fixture integrity

## Goal
Close the gaps the M0 evaluator found in the harness (defects D3, D5, D6 in `harness/reviews/M0.md`). The owner's delegate approved D3,
which tightens hook policy, on 2026-12-13.

## Read first
- harness/reviews/M0.md (defects D3, D5, D6)
- .claude/hooks/git-guard.sh, .claude/hooks/post-edit.sh, scripts/verify.sh, tool/harness_selftest.sh, tool/make_fixtures.py

## Tasks
- [ ] D3: `git-guard.sh` blocks push and the other guarded git subcommands when global options come first (`git -C <dir> push`,
      `git -c k=v push`, combinations). Recursive deletes of protected paths are blocked in every form: `rm -r -f`, `rm -fr`,
      `rm --recursive --force`, and quoted paths (`"fixtures"`, `'harness/'`).
      Add the matching deny rules in `.claude/settings.json` only if a rule pattern can express them; the hook is the real guard.
- [ ] D5: `scripts/verify.sh` (fast mode) fails if `harness/features.json` differs from `HEAD` in anything but `passes`
      (`jq -S '[.features[] | del(.passes)]'`). Skip the check when HEAD has no features.json.
- [ ] D6: `verify.sh --full` runs `python tool/make_fixtures.py check`; `fixtures/SOURCES.md` lists a sha256 for each fixture, and the
      check verifies them.
- [ ] Add a self-test case for each new behaviour to `tool/harness_selftest.sh`. Existing allow cases (`git commit -m x`, `git status`,
      `rm -rf build`) must still pass.

## Acceptance
- `bash tool/harness_selftest.sh` passes, with blocking cases for: `git -C . push`, `git -c k=v push`, `rm -r -f fixtures`, `rm -rf "fixtures"`,
  `rm --recursive --force fixtures`.
- The self-test has a case where a non-`passes` change to a temp copy of features.json, written without the Edit tool, makes the verify check fail.
- Tampering with a copy of a fixture makes the fixture check fail.
- `bash scripts/verify.sh` and `bash scripts/verify.sh --full` are green.

## Verify
```bash
bash tool/harness_selftest.sh
bash scripts/verify.sh --full
```

## Out of scope
- Changing which commands are allowed in `.claude/settings.json`
