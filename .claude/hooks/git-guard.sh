#!/usr/bin/env bash
# PreToolUse(Bash): block destructive or out-of-policy commands. Exit 2 = block with reason.
input="$(cat)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)"
[ -z "$cmd" ] && exit 0

block() { echo "Blocked by git-guard: $1" >&2; exit 2; }

# Normalise before matching: drop quotes ("push", 'fixtures') and git's global options, so that
# `git -C dir push`, `git -c k=v push` and `git --no-pager -C x push` all read as `git push`.
norm="$(printf '%s' "$cmd" | tr -d "\"'")"
while :; do
  next="$(printf '%s' "$norm" | sed -E \
    -e 's/(^|[^[:alnum:]_.-])git +(-C|-c|--git-dir|--work-tree|--namespace|--exec-path|--config-env|--super-prefix) +[^ ]+ +/\1git /g' \
    -e 's/(^|[^[:alnum:]_.-])git +(--[a-z-]+=[^ ]+|--no-pager|--paginate|--bare|--no-replace-objects|--literal-pathspecs|--glob-pathspecs|--noglob-pathspecs|--icase-pathspecs|--no-optional-locks|-P|-p) +/\1git /g')"
  [ "$next" = "$norm" ] && break
  norm="$next"
done

m() { printf '%s' "$norm" | grep -qE "$1"; }
m '(^|[;&|( ])git +push([ ;&|)]|$)'               && block "no git push — the owner pushes."
m 'git +reset +--hard'                           && block "no hard resets. Use git stash or a new commit."
m 'git +clean +-[a-zA-Z]*f'                      && block "no git clean -f."
m 'git +(rebase|filter-branch|filter-repo)'      && block "no history rewriting."
m 'git +branch +-D'                              && block "no force-deleting branches."
m 'git +commit .*--amend'                        && block "no amending; make a new commit."
m 'git +submodule +(deinit|update +--remote)'    && block "MuPDF submodule is pinned; changing it needs an ADR."
m '(--no-verify|--dangerously)'                  && block "bypass flags are not allowed."

# Recursive rm of a protected path, whatever the flag spelling: -rf, -fr, -r -f, -R, --recursive.
protected='^(/|~|\.|\*|fixtures|harness|docs|third_party)(/.*)?$'
while IFS= read -r segment; do
  read -ra words <<<"$segment"
  [ "${#words[@]}" -gt 0 ] || continue
  i=0
  case "${words[0]}" in sudo|command|builtin|exec|nohup|time) i=1 ;; esac
  [[ "${words[$i]:-}" == rm || "${words[$i]:-}" == */rm ]] || continue
  recursive=0
  targets=()
  for w in "${words[@]:$((i + 1))}"; do
    case "$w" in
      --recursive) recursive=1 ;;
      --*) ;;
      -*) [[ "$w" == *[rR]* ]] && recursive=1 ;;
      *) targets+=("$w") ;;
    esac
  done
  if [ "$recursive" = 1 ]; then
    for t in "${targets[@]}"; do
      [[ "$t" =~ $protected ]] && block "recursive delete of a protected path ($t)."
    done
  fi
done < <(printf '%s\n' "$norm" | tr ';&|()' '\n\n\n\n\n')
exit 0
