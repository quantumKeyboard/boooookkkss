#!/usr/bin/env bash
# PostToolUse(Edit|Write|MultiEdit): format + analyze the edited file. Exit 2 feeds errors back to Claude.
input="$(cat)"
file="$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty' 2>/dev/null)"
[ -z "$file" ] && exit 0
[ -f "$file" ] || exit 0

case "$file" in
  *.dart)
    dart format "$file" >/dev/null 2>&1
    out="$(dart analyze "$file" 2>&1)"
    if printf '%s' "$out" | grep -qE '^\s*(error|warning) '; then
      echo "dart analyze found problems in $file — fix them before continuing:" >&2
      printf '%s\n' "$out" | grep -E '^\s*(error|warning) ' | head -30 >&2
      exit 2
    fi
    ;;
  *.c|*.h)
    if command -v clang-format >/dev/null 2>&1; then clang-format -i "$file" 2>/dev/null; fi
    ;;
  */harness/features.json|harness/features.json)
    # Guard: only the "passes" field may change.
    if command -v git >/dev/null 2>&1 && git rev-parse --verify HEAD >/dev/null 2>&1 \
       && git cat-file -e HEAD:harness/features.json 2>/dev/null; then
      old="$(git show HEAD:harness/features.json | jq -S '[.features[] | del(.passes)]' 2>/dev/null)"
      new="$(jq -S '[.features[] | del(.passes)]' "$file" 2>/dev/null)"
      if [ -z "$new" ]; then echo "features.json is no longer valid JSON. Restore it." >&2; exit 2; fi
      if [ "$old" != "$new" ]; then
        echo "features.json: only the 'passes' field may change. Revert other edits (git checkout -p harness/features.json)." >&2
        exit 2
      fi
    fi
    ;;
esac
exit 0
