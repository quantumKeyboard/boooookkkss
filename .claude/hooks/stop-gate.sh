#!/usr/bin/env bash
# Stop: refuse to finish while changed code fails checks. Exit 2 = keep working.
input="$(cat)"
active="$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)"
[ "$active" = "true" ] && exit 0                       # already blocked once this turn; don't loop forever
[ -f ".claude/skip-stop-gate" ] && exit 0              # owner escape hatch (git-ignored)
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0

changed="$(git status --porcelain -uall 2>/dev/null | awk '{print $NF}' | grep -E '\.(dart|c|h|yaml)$' || true)"
[ -z "$changed" ] && exit 0

if ! out="$(bash scripts/verify.sh --changed 2>&1)"; then
  echo "verify.sh --changed is failing. Fix it (or revert) before stopping. Last output:" >&2
  printf '%s\n' "$out" | tail -40 >&2
  exit 2
fi
exit 0
