#!/usr/bin/env bash
# Fast tests for build_mupdf_android.sh: argument errors, path normalisation and the failure path.
# No real compile: a fake NDK and a fake `make` that logs its arguments and fails.
#
#   bash native/scripts/test_build_mupdf_android.sh          fast tests (seconds)
#   bash native/scripts/test_build_mupdf_android.sh --real   also a real clean x86_64 build with the SDK path in
#                                                            backslash form and ANDROID_NDK_HOME unset (minutes)
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
script="$root/native/scripts/build_mupdf_android.sh"
mupdf="$root/third_party/mupdf"
prebuilt="$root/native/prebuilt"
real=0
[ "${1:-}" = "--real" ] && real=1
pass=0
failed=0

ok()   { echo "  ok   $1"; pass=$((pass + 1)); }
bad()  { echo "  FAIL $1" >&2; failed=$((failed + 1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) host="windows-x86_64" ;;
  Darwin)               host="darwin-x86_64" ;;
  *)                    host="linux-x86_64" ;;
esac

tmp="$(mktemp -d)"
sentinels=()
cleanup() {
  rm -rf "$tmp"
  for f in "${sentinels[@]}"; do rm -f "$f"; done
}
trap cleanup EXIT

# A fake SDK with one NDK, no NDK-bundled make; a fake `make` first on PATH that logs and fails with 7.
fake_sdk="$tmp/Android sdk"
mkdir -p "$fake_sdk/ndk/99.0.0/toolchains/llvm/prebuilt/$host/bin" "$tmp/bin"
cat > "$tmp/bin/make" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$FAKE_MAKE_LOG"
for a in "$@"; do case "$a" in OUT=*) out="${a#OUT=}" ;; esac; done
# cwd is third_party/mupdf, so OUT resolves as make would see it.
if [ -n "$(ls -A "$out" 2>/dev/null)" ]; then echo "OUT-NOT-EMPTY" >> "$FAKE_MAKE_LOG"; fi
exit 7
EOF
chmod +x "$tmp/bin/make"
export FAKE_MAKE_LOG="$tmp/make.log"

# Run the build script with a clean Android environment plus the given assignments.
run() {
  env -u ANDROID_NDK_HOME -u ANDROID_SDK_ROOT -u ANDROID_HOME PATH="$tmp/bin:$PATH" "$@" \
    bash "$script" "${args[@]}" >"$tmp/out.log" 2>&1
}

submodule_clean() { [ -z "$(git -C "$mupdf" status --porcelain)" ]; }

echo "== unknown ABI exits 2 before touching anything"
rm -f "$FAKE_MAKE_LOG"
args=(bogusabi); run ANDROID_SDK_ROOT="$fake_sdk"; rc=$?
check "exit code is 2 (got $rc)" '[ "$rc" = 2 ]'
check "make never ran" '[ ! -e "$FAKE_MAKE_LOG" ]'
check "submodule is clean" submodule_clean
args=(--clean x86_64 bogusabi); run ANDROID_SDK_ROOT="$fake_sdk"; rc=$?
check "a bad ABI after a good one also exits 2 (got $rc)" '[ "$rc" = 2 ]'
check "make never ran" '[ ! -e "$FAKE_MAKE_LOG" ]'

echo "== a failing --clean build keeps the previous libs"
dest="$prebuilt/android/x86_64"
mkdir -p "$dest" "$prebuilt/obj/android-x86_64"
for lib in libmupdf.a libmupdf-third.a; do
  [ -e "$dest/$lib" ] || { echo "sentinel" > "$dest/$lib"; sentinels+=("$dest/$lib"); }
done
obj_marker="$prebuilt/obj/android-x86_64/.t111-marker"
touch "$obj_marker"; sentinels+=("$obj_marker")
before="$(cd "$dest" && sha256sum libmupdf.a libmupdf-third.a)"
args=(--clean x86_64); run ANDROID_SDK_ROOT="$fake_sdk"; rc=$?
after="$(cd "$dest" && sha256sum libmupdf.a libmupdf-third.a 2>/dev/null)"
check "exit code is make's 7, not 127 (got $rc)" '[ "$rc" = 7 ]'
check "make ran" '[ -e "$FAKE_MAKE_LOG" ]'
check "libs in native/prebuilt/android/x86_64 are unchanged" '[ "$before" = "$after" ]'
check "previous objects are kept" '[ -e "$obj_marker" ]'
check "no staging directories are left behind" \
  '[ -z "$(ls -A "$prebuilt/obj" | grep -E "\.(tmp|new|old)" ; ls -A "$prebuilt/android" | grep -E "\.(tmp|new|old)")" ]'
check "the --clean build ran in an empty object directory" '! grep -qx OUT-NOT-EMPTY "$FAKE_MAKE_LOG"'
check "submodule is clean" submodule_clean

echo "== a non-clean failing build keeps the previous libs too"
args=(x86_64); run ANDROID_SDK_ROOT="$fake_sdk"; rc=$?
after="$(cd "$dest" && sha256sum libmupdf.a libmupdf-third.a 2>/dev/null)"
check "exit code is 7 (got $rc)" '[ "$rc" = 7 ]'
check "libs are unchanged" '[ "$before" = "$after" ]'
check "the incremental build reuses the object directory" \
  'grep -qx "OUT=../../native/prebuilt/obj/android-x86_64" "$FAKE_MAKE_LOG" && grep -qx OUT-NOT-EMPTY "$FAKE_MAKE_LOG"'

if command -v cygpath >/dev/null 2>&1; then
  sdk_w="$(cygpath -w "$fake_sdk")"   # C:\...\Android sdk
  sdk_m="$(cygpath -m "$fake_sdk")"   # C:/.../Android sdk
  ndk_w="$(cygpath -w "$fake_sdk/ndk/99.0.0")"
  want_cc="CC=$sdk_m/ndk/99.0.0/toolchains/llvm/prebuilt/$host/bin/clang.exe --target=x86_64-linux-android26"
  for form in "ANDROID_SDK_ROOT=$sdk_w" "ANDROID_SDK_ROOT=$sdk_m" "ANDROID_HOME=$sdk_w" "ANDROID_NDK_HOME=$ndk_w"; do
    echo "== path normalisation: ${form%%=*} = ${form#*=}"
    rm -f "$FAKE_MAKE_LOG"
    args=(x86_64); run "$form"; rc=$?
    check "the build reached make (exit 7, got $rc)" '[ "$rc" = 7 ]'
    check "CC is a forward-slash path" 'grep -qxF "$want_cc" "$FAKE_MAKE_LOG"'
    check "no backslash reaches make" '! grep -q "\\\\" "$FAKE_MAKE_LOG"'
  done
else
  echo "== path normalisation: skipped (no cygpath on this host)"
fi

if [ "$real" = 1 ]; then
  sdk="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-${LOCALAPPDATA:-}/Android/sdk}}"
  sdk_w="$(cygpath -w "$sdk" 2>/dev/null || printf '%s' "$sdk")"
  echo "== real: ANDROID_SDK_ROOT='$sdk_w', ANDROID_NDK_HOME unset, --clean x86_64"
  started=$SECONDS
  env -u ANDROID_NDK_HOME -u ANDROID_HOME ANDROID_SDK_ROOT="$sdk_w" \
    bash "$script" --clean x86_64 >"$tmp/real.log" 2>&1; rc=$?
  tail -n 3 "$tmp/real.log"
  echo "  ($((SECONDS - started)) s)"
  check "real clean build succeeds (got $rc)" '[ "$rc" = 0 ]'
  check "both libs exist" '[ -s "$prebuilt/android/x86_64/libmupdf.a" ] && [ -s "$prebuilt/android/x86_64/libmupdf-third.a" ]'
  check "no .old/.new directories are left" '[ ! -e "$prebuilt/obj/android-x86_64.old" ] && [ ! -e "$prebuilt/android/x86_64.new" ]'
  check "submodule is clean" submodule_clean
fi

echo
echo "$pass passed, $failed failed"
[ "$failed" = 0 ]
