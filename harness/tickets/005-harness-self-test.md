---
id: 005
title: "Harness self-test"
phase: 0
type: chore
status: in-progress
labels: [harness]
milestone: M0
blocked_by: [001]
features: [F-SET-02]
modules: []
---

# 005 · Harness self-test

## Goal
Prove the hooks and guards work, so the inner loop can be trusted.

## Read first
- harness/README.md
- .claude/settings.json
- .claude/hooks/

## Tasks
- [ ] Write `tool/harness_selftest.sh` that pipes synthetic hook JSON into each hook and asserts exit codes: post-edit flags a .dart file with an analyzer error (temp file), git-guard blocks `git push`, `git reset --hard`, `rm -rf fixtures` and allows `git commit -m x`, post-edit rejects a features.json edit that renames a feature but accepts a `passes` flip (use a temp copy + temp git repo).
- [ ] Wire it into `scripts/verify.sh` as a fast step that runs when `.claude/` or `harness/` changed (edit verify.sh minimally).

## Acceptance
- `bash tool/harness_selftest.sh` passes and prints each case.
- verify.sh still exits 0.

## Verify
```bash
bash tool/harness_selftest.sh
bash scripts/verify.sh
```

## Out of scope
- Changing hook policies (propose instead)
