#!/usr/bin/env bash
# Harness self-test: pipe synthetic hook JSON into each hook and assert exit codes.
#   bash tool/harness_selftest.sh
# Covers .claude/hooks/git-guard.sh and .claude/hooks/post-edit.sh. Hook policies are NOT changed here.
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GUARD="$ROOT/.claude/hooks/git-guard.sh"
POST="$ROOT/.claude/hooks/post-edit.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

PASS=0
FAILS=0
ok()   { printf '  \033[32mPASS\033[0m %s\n' "$*"; PASS=$((PASS + 1)); }
bad()  { printf '  \033[31mFAIL\033[0m %s\n' "$*"; FAILS=$((FAILS + 1)); }

# expect_exit <expected-code> <description> <cwd> <hook> <json>
expect_exit() {
  local want="$1" desc="$2" cwd="$3" hook="$4" json="$5" got
  ( cd "$cwd" && printf '%s' "$json" | bash "$hook" >/dev/null 2>"$TMP/stderr" )
  got=$?
  if [ "$got" -eq "$want" ]; then ok "$desc (exit $got)"; else bad "$desc (expected exit $want, got $got: $(head -c 200 "$TMP/stderr"))"; fi
}

bash_json() { jq -n --arg c "$1" '{tool_name:"Bash",tool_input:{command:$c}}'; }
edit_json() { jq -n --arg f "$1" '{tool_name:"Edit",tool_input:{file_path:$f}}'; }

command -v jq >/dev/null 2>&1 || { echo "jq is required"; exit 1; }

echo "== settings.json wiring =="
wired() { jq -e --arg ev "$1" --arg m "$2" --arg h "$3" \
  '.hooks[$ev][]? | select(.matcher == $m) | .hooks[]? | select(.command | contains($h))' \
  "$ROOT/.claude/settings.json" >/dev/null 2>&1; }
if wired PreToolUse Bash git-guard.sh; then ok "PreToolUse Bash -> git-guard.sh"; else bad "PreToolUse Bash -> git-guard.sh not registered"; fi
if wired PostToolUse 'Edit|Write|MultiEdit' post-edit.sh; then ok "PostToolUse Edit|Write|MultiEdit -> post-edit.sh"; else bad "PostToolUse -> post-edit.sh not registered"; fi

echo "== git-guard (PreToolUse: Bash) =="
guard() { expect_exit "$1" "$2: $3" "$ROOT" "$GUARD" "$(bash_json "$3")"; }
guard 2 "blocks" "git push"
guard 2 "blocks" "git push origin main"
guard 2 "blocks" "git reset --hard HEAD~1"
guard 2 "blocks" "rm -rf fixtures"
guard 2 "blocks" "git clean -fd"
guard 2 "blocks" "git commit --amend -m x"
guard 2 "blocks" "git commit -m x --no-verify"
guard 2 "blocks" "git -C . push"
guard 2 "blocks" "git -c k=v push"
guard 2 "blocks" "git --no-pager -C . -c a=b push origin main"
guard 2 "blocks" "git \"push\""
guard 2 "blocks" "cd app && git push"
guard 2 "blocks" "git -C . reset --hard"
guard 2 "blocks" "rm -r -f fixtures"
guard 2 "blocks" "rm -fr harness/"
guard 2 "blocks" "rm -rf \"fixtures\""
guard 2 "blocks" "rm -rf 'harness/'"
guard 2 "blocks" "rm --recursive --force fixtures"
guard 2 "blocks" "rm -R docs"
guard 2 "blocks" "ls; rm -rf third_party/mupdf"
guard 2 "blocks" "sudo rm -rf /"
guard 2 "blocks" "/usr/bin/git push"
guard 2 "blocks" "git.exe push"
guard 2 "blocks" 'echo `git push`'
guard 2 "blocks" "git	push"
guard 2 "blocks" "git -C \"D:/a b\" push"
guard 2 "blocks" "FOO=1 rm -rf fixtures"
guard 2 "blocks" "env rm -rf harness"
guard 2 "blocks" "ls | xargs rm -rf docs"
guard 2 "blocks" "find fixtures -name x -delete"
guard 2 "blocks" "rm -rf ./"
guard 2 "blocks" "rm -rf ~"
guard 0 "allows" "rm -rf ./build"
guard 0 "allows" "rm -rf ~/tmp/scratch"
guard 0 "allows" "find build -delete"
guard 0 "allows" "rm -rf build"
guard 0 "allows" "rm fixtures/tmp.txt"
guard 0 "allows" "rm -rf native/libreader/build"
guard 0 "allows" "git -C third_party/mupdf status"
guard 0 "allows" "git log --oneline -5"
guard 0 "allows" "git commit -m x"
guard 0 "allows" "git status"
guard 0 "allows" "bash scripts/verify.sh"
expect_exit 0 "allows empty/non-Bash input" "$ROOT" "$GUARD" '{}'

echo "== post-edit: dart analyze (PostToolUse: Edit|Write) =="
mkdir -p "$TMP/dart"
printf 'int x = "not an int";\nvoid main() {}\n' > "$TMP/dart/bad.dart"
printf 'void main() {}\n' > "$TMP/dart/good.dart"
expect_exit 2 "flags a .dart file with an analyzer error" "$TMP/dart" "$POST" "$(edit_json "$TMP/dart/bad.dart")"
expect_exit 0 "accepts a clean .dart file" "$TMP/dart" "$POST" "$(edit_json "$TMP/dart/good.dart")"
expect_exit 0 "ignores a missing file" "$TMP/dart" "$POST" "$(edit_json "$TMP/dart/missing.dart")"

echo "== post-edit: features.json guard (temp git repo) =="
REPO="$TMP/repo"
mkdir -p "$REPO/harness"
cat > "$REPO/harness/features.json" <<'JSON'
{
  "_rules": "test",
  "features": [
    {"id": "F-T-01", "phase": 0, "title": "First", "acceptance": ["a", "b"], "passes": false},
    {"id": "F-T-02", "phase": 0, "title": "Second", "acceptance": ["c"], "passes": false}
  ]
}
JSON
(
  cd "$REPO" || exit 1
  git init -q . \
    && git config core.autocrlf false \
    && git -c user.name=selftest -c user.email=selftest@example.invalid add harness/features.json \
    && git -c user.name=selftest -c user.email=selftest@example.invalid -c commit.gpgsign=false commit -q -m init
) || { echo "could not create temp git repo"; exit 1; }
FJ="$REPO/harness/features.json"

jq '.features[0].passes = true' "$FJ" > "$TMP/f.json" && cp "$TMP/f.json" "$FJ"
expect_exit 0 "accepts a 'passes' flip" "$REPO" "$POST" "$(edit_json "$FJ")"

git -C "$REPO" checkout -q -- harness/features.json
jq '.features[0].title = "Renamed"' "$FJ" > "$TMP/f.json" && cp "$TMP/f.json" "$FJ"
expect_exit 2 "rejects renaming a feature" "$REPO" "$POST" "$(edit_json "$FJ")"

git -C "$REPO" checkout -q -- harness/features.json
jq '.features[0].acceptance += ["extra step"]' "$FJ" > "$TMP/f.json" && cp "$TMP/f.json" "$FJ"
expect_exit 2 "rejects reword/adding an acceptance step" "$REPO" "$POST" "$(edit_json "$FJ")"

git -C "$REPO" checkout -q -- harness/features.json
jq 'del(.features[1])' "$FJ" > "$TMP/f.json" && cp "$TMP/f.json" "$FJ"
expect_exit 2 "rejects removing a feature" "$REPO" "$POST" "$(edit_json "$FJ")"

git -C "$REPO" checkout -q -- harness/features.json
printf '{ not json' > "$FJ"
expect_exit 2 "rejects invalid JSON" "$REPO" "$POST" "$(edit_json "$FJ")"

echo "== verify: features.json may change only in 'passes' (tool/check_features.sh, no Edit tool) =="
CHECK="$ROOT/tool/check_features.sh"
check_features() {
  local want="$1" desc="$2" got
  bash "$CHECK" "$REPO" >/dev/null 2>"$TMP/stderr"; got=$?
  if [ "$got" -eq "$want" ]; then ok "$desc (exit $got)"; else bad "$desc (expected exit $want, got $got: $(head -c 200 "$TMP/stderr"))"; fi
}
git -C "$REPO" checkout -q -- harness/features.json
check_features 0 "unchanged features.json passes"
jq '.features[1].passes = true' "$FJ" > "$TMP/f.json" && cp "$TMP/f.json" "$FJ"
check_features 0 "a 'passes' flip written by cp passes"
git -C "$REPO" checkout -q -- harness/features.json
sed -i 's/"Second"/"Second, reworded"/' "$FJ"
check_features 1 "a title reworded by sed fails"
git -C "$REPO" checkout -q -- harness/features.json
jq '.features += [{"id":"F-T-03","phase":0,"title":"New","acceptance":["x"],"passes":false}]' "$FJ" > "$TMP/f.json" && cp "$TMP/f.json" "$FJ"
check_features 1 "an added feature fails"
git -C "$REPO" checkout -q -- harness/features.json

echo "== fixtures: SHA-256 in SOURCES.md (make_fixtures.py check DIR) =="
PY="$(command -v python || command -v python3)"
cp -r "$ROOT/fixtures" "$TMP/fixtures"
if "$PY" "$ROOT/tool/make_fixtures.py" check "$TMP/fixtures" >/dev/null 2>&1; then ok "an untouched copy passes"; else bad "an untouched copy fails"; fi
printf 'x' >> "$TMP/fixtures/story.fb2"
if "$PY" "$ROOT/tool/make_fixtures.py" check "$TMP/fixtures" >"$TMP/fx.log" 2>&1; then
  bad "a tampered story.fb2 passes"
elif grep -q "story.fb2: SHA-256 differs" "$TMP/fx.log"; then ok "a tampered story.fb2 fails on its SHA-256"
else bad "a tampered story.fb2 fails for another reason: $(head -c 200 "$TMP/fx.log")"; fi

echo
if [ "$FAILS" -ne 0 ]; then
  printf '\033[31mharness self-test: %d passed, %d FAILED\033[0m\n' "$PASS" "$FAILS"
  exit 1
fi
printf '\033[32mharness self-test: %d passed\033[0m\n' "$PASS"
