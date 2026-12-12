#!/usr/bin/env bash
# PreToolUse(Bash): block destructive or out-of-policy commands. Exit 2 = block with reason.
input="$(cat)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)"
[ -z "$cmd" ] && exit 0

block() { echo "Blocked by git-guard: $1" >&2; exit 2; }

printf '%s' "$cmd" | grep -qE '(^|[;&| ])git +push( |$)'                 && block "no git push — the owner pushes after milestone review."
printf '%s' "$cmd" | grep -qE 'git +reset +--hard'                       && block "no hard resets. Use git stash or a new commit."
printf '%s' "$cmd" | grep -qE 'git +clean +-[a-zA-Z]*f'                  && block "no git clean -f."
printf '%s' "$cmd" | grep -qE 'git +(rebase|filter-branch|filter-repo)'  && block "no history rewriting."
printf '%s' "$cmd" | grep -qE 'git +branch +-D'                          && block "no force-deleting branches."
printf '%s' "$cmd" | grep -qE 'git +commit .*--amend'                    && block "no amending; make a new commit."
printf '%s' "$cmd" | grep -qE 'git +submodule +(deinit|update +--remote)' && block "MuPDF submodule is pinned; changing it needs an ADR."
printf '%s' "$cmd" | grep -qE 'rm +-[a-zA-Z]*r[a-zA-Z]*f? +(/|~|\.|\*|fixtures|harness|docs|third_party)( |/|$)' && block "recursive delete of a protected path."
printf '%s' "$cmd" | grep -qE '(--no-verify|--dangerously)'              && block "bypass flags are not allowed."
exit 0
