#!/usr/bin/env bash
# harness/features.json may differ from HEAD only in `passes` fields (CLAUDE.md hard rule). Catches edits
# the post-edit hook never sees (sed, python, cp). Run from a repo root, or pass one.
#   bash tool/check_features.sh [repo-dir]
set -uo pipefail
cd "${1:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}" || exit 1
f=harness/features.json
[ -f "$f" ] || exit 0
git cat-file -e "HEAD:$f" 2>/dev/null || exit 0   # no committed baseline yet
strip='del(.features[]?.passes)'
now="$(jq -S "$strip" "$f" 2>/dev/null)" || { echo "features.json is invalid JSON" >&2; exit 1; }
was="$(git show "HEAD:$f" | jq -S "$strip")"
if [ "$now" != "$was" ]; then
  echo "features.json differs from HEAD in more than 'passes' (only 'passes' may change):" >&2
  diff <(printf '%s\n' "$was") <(printf '%s\n' "$now") | head -20 >&2
  exit 1
fi
