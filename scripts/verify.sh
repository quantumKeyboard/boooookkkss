#!/usr/bin/env bash
# Single entry point for checks. Used by agents, hooks, the loop and the evaluator.
#   bash scripts/verify.sh            format check + analyze + unit/widget tests (all packages)
#   bash scripts/verify.sh --changed  same, only for packages with uncommitted changes
#   bash scripts/verify.sh --native   build + run native C tests
#   bash scripts/verify.sh --full     everything + integration tests on Windows desktop
set -uo pipefail
cd "$(git rev-parse --show-toplevel 2>/dev/null || pwd)"

MODE="${1:-all}"
FAIL=0
step() { printf '\n\033[36m== %s\033[0m\n' "$*"; }
fail() { printf '\033[31mFAIL: %s\033[0m\n' "$*"; FAIL=1; }

# All Dart/Flutter packages in the workspace (dirs containing pubspec.yaml, excluding the root and build dirs).
all_packages() {
  find app packages -name pubspec.yaml -not -path '*/.dart_tool/*' -not -path '*/build/*' \
       -not -path '*/example/*' 2>/dev/null | xargs -r -n1 dirname | sort -u
}
changed_packages() {
  local files; files="$(git status --porcelain -uall 2>/dev/null | awk '{print $NF}')"
  for p in $(all_packages); do
    printf '%s\n' "$files" | grep -q "^$p/" && echo "$p"
  done
}
is_flutter() { grep -qE '^\s*flutter:\s*$|sdk:\s*flutter' "$1/pubspec.yaml"; }

run_dart_checks() {
  local pkgs="$1"
  if [ -z "$pkgs" ]; then echo "(no Dart packages to check)"; return; fi
  step "dart format (check)"
  # shellcheck disable=SC2086
  dart format --output=none --set-exit-if-changed $pkgs >/dev/null 2>&1 || fail "unformatted files (run: dart format $pkgs)"
  for p in $pkgs; do
    step "analyze $p"
    ( cd "$p" && if is_flutter .; then flutter analyze --no-pub; else dart analyze; fi ) || fail "analyze $p"
    if [ -d "$p/test" ]; then
      step "test $p"
      ( cd "$p" && if is_flutter .; then flutter test --no-pub; else dart test; fi ) || fail "tests $p"
    fi
  done
}

run_native() {
  if [ ! -f native/libreader/CMakeLists.txt ]; then echo "(native/libreader not scaffolded yet)"; return; fi
  step "native: configure + build"
  cmake -S native/libreader -B native/libreader/build -DLR_BUILD_TESTS=ON >/dev/null || { fail "cmake configure"; return; }
  cmake --build native/libreader/build --config Debug || { fail "native build"; return; }
  step "native: tests"
  ( cd native/libreader/build && ctest -C Debug --output-on-failure ) || fail "native tests"
}

run_integration() {
  if [ ! -d app/integration_test ]; then echo "(no integration tests yet)"; return; fi
  step "integration tests (windows)"
  ( cd app && flutter test integration_test -d windows ) || fail "integration tests"
}

# Sanity: harness files must stay valid.
step "harness sanity"
if [ -f harness/features.json ]; then jq empty harness/features.json 2>/dev/null || fail "features.json is invalid JSON"; fi
bash tool/check_features.sh || fail "features.json: only 'passes' may change (tool/check_features.sh)"

# Harness self-test: runs when hooks/harness files changed (or in --full).
if [ "$MODE" = "--full" ] || git status --porcelain -uall 2>/dev/null | awk '{print $NF}' | grep -qE '^(\.claude/|harness/|tool/harness_selftest\.sh)'; then
  step "harness self-test"
  st_out="$(bash tool/harness_selftest.sh 2>&1)" || { printf '%s\n' "$st_out" | tail -20; fail "harness self-test"; }
fi

case "$MODE" in
  --changed) run_dart_checks "$(changed_packages | xargs)";
             if git status --porcelain -uall | awk '{print $NF}' | grep -q '^native/'; then run_native; fi ;;
  --native)  run_native ;;
  --full)    step "fixtures (expected.json + SHA-256)"
             python tool/make_fixtures.py check || fail "fixtures check"
             run_dart_checks "$(all_packages | xargs)"; run_native; run_integration ;;
  all|*)     run_dart_checks "$(all_packages | xargs)" ;;
esac

if [ "$FAIL" -ne 0 ]; then printf '\n\033[31mverify: FAILED\033[0m\n'; exit 1; fi
printf '\n\033[32mverify: OK\033[0m\n'
