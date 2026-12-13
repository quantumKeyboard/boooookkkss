#!/usr/bin/env bash
# PreToolUse(Bash): block destructive or out-of-policy commands. Exit 2 = block with reason.
input="$(cat)"
cmd="$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)"
[ -z "$cmd" ] && exit 0

block() { echo "Blocked by git-guard: $1" >&2; exit 2; }

# Normalise before matching, so that `git -C dir push`, `git -c k=v push`, `/usr/bin/git push`, `git.exe push`
# and `git --no-pager -C x push` all read as `git push`: tabs become spaces, `.../git(.exe)` becomes `git`, and
# git's global options are dropped. Two variants: quotes removed ("push" → push) and quoted strings collapsed
# to one word (-C "D:/a b" → -C Q). Every rule is checked against both.
normalise() {
  local s="$1" next
  s="$(printf '%s' "$s" | tr '\t' ' ' | sed -E 's#(^|[^[:alnum:]_.-])[^ ;&|()`$]*/git(\.exe)?( )#\1git\3#g; s#(^|[^[:alnum:]_.-])git\.exe( )#\1git\2#g')"
  while :; do
    next="$(printf '%s' "$s" | sed -E \
      -e 's/(^|[^[:alnum:]_.-])git +(-C|-c|--git-dir|--work-tree|--namespace|--exec-path|--config-env|--super-prefix) +[^ ]+ +/\1git /g' \
      -e 's/(^|[^[:alnum:]_.-])git +(--[a-z-]+=[^ ]+|--no-pager|--paginate|--bare|--no-replace-objects|--literal-pathspecs|--glob-pathspecs|--noglob-pathspecs|--icase-pathspecs|--no-optional-locks|-P|-p) +/\1git /g')"
    [ "$next" = "$s" ] && break
    s="$next"
  done
  printf '%s' "$s"
}
unquoted="$(printf '%s' "$cmd" | tr -d "\"'")"
collapsed="$(printf '%s' "$cmd" | sed -E "s/\"[^\"]*\"/Q/g; s/'[^']*'/Q/g")"
norms=("$(normalise "$unquoted")" "$(normalise "$collapsed")")
norm="${norms[0]}"

m() { local n; for n in "${norms[@]}"; do printf '%s' "$n" | grep -qE "$1" && return 0; done; return 1; }
m '(^|[^[:alnum:]_.-])git +push([ ;&|)`]|$)'      && block "no git push — the owner pushes."
m 'git +reset +--hard'                           && block "no hard resets. Use git stash or a new commit."
m 'git +clean +-[a-zA-Z]*f'                      && block "no git clean -f."
m 'git +(rebase|filter-branch|filter-repo)'      && block "no history rewriting."
m 'git +branch +-D'                              && block "no force-deleting branches."
m 'git +commit .*--amend'                        && block "no amending; make a new commit."
m 'git +submodule +(deinit|update +--remote)'    && block "MuPDF submodule is pinned; changing it needs an ADR."
m '(--no-verify|--dangerously)'                  && block "bypass flags are not allowed."

# Recursive rm of a protected path, whatever the flag spelling: -rf, -fr, -r -f, -R, --recursive.
# Protected: the root, home or current directory themselves, a bare *, and the repo's protected trees.
protected='^(/|/\*|~|~/|~/\*|\.|\./|\./\*|\*|(\./)?(fixtures|harness|docs|third_party)(/.*)?)$'
m '(^|[^[:alnum:]_.-])find +(\./)?(fixtures|harness|docs|third_party)(/[^ ]*)?( .*)? -delete' \
  && block "find -delete in a protected path."
while IFS= read -r segment; do
  read -ra words <<<"$segment"
  [ "${#words[@]}" -gt 0 ] || continue
  # Skip what can come before the command itself: VAR=value assignments and wrapper commands (plus their options).
  i=0
  while [ "$i" -lt "${#words[@]}" ]; do
    case "${words[$i]}" in
      [A-Za-z_]*=*|sudo|command|builtin|exec|nohup|time|env|nice|xargs|-*) i=$((i + 1)) ;;
      *) break ;;
    esac
  done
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
