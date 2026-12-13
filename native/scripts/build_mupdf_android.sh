#!/usr/bin/env bash
# Build MuPDF (pinned submodule third_party/mupdf) as static libraries for Android.
#
#   bash native/scripts/build_mupdf_android.sh [--debug] [--clean] [ABI ...]
#
# ABIs default to: arm64-v8a x86_64.   Min API level: 26 (override with ANDROID_API=NN).
# Output (git-ignored):
#   native/prebuilt/android/<abi>/libmupdf.a        MuPDF core (fitz, pdf, html, ...)
#   native/prebuilt/android/<abi>/libmupdf-third.a  bundled third-party code (freetype, harfbuzz, ...)
#   native/prebuilt/obj/android-<abi>/              intermediate objects
#
# NDK discovery: $ANDROID_NDK_HOME, else the highest version under $ANDROID_SDK_ROOT (or $ANDROID_HOME)/ndk.
# These may be in Windows form (C:\...\sdk or C:/.../sdk); they are normalised to forward slashes.
# --clean builds into fresh directories and replaces the libs and objects only if the build succeeds.
#
# Why MuPDF's own Makefile and not platform/java/Android.mk (ndk-build)? Android.mk hard-codes
# -DTOFU_NOTO/-DTOFU_CJK/-DTOFU_SIL and only compiles the URW fonts, i.e. no Noto fallback fonts at all.
# We want the same font set as the Windows build (build_mupdf_windows.ps1): only the CJK-ext, emoji and
# historic font sets are dropped. MuPDF sources are not modified; the Makefile is driven from outside.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
mupdf="$root/third_party/mupdf"
api="${ANDROID_API:-26}"
build="release"
clean=0
abis=()

for arg in "$@"; do
  case "$arg" in
    --debug) build="debug" ;;
    --clean) clean=1 ;;
    -h|--help) sed -n '2,14p' "${BASH_SOURCE[0]}"; exit 0 ;;
    -*) echo "unknown option: $arg" >&2; exit 2 ;;
    arm64-v8a|x86_64) abis+=("$arg") ;;
    *) echo "unsupported ABI: $arg (supported: arm64-v8a x86_64)" >&2; exit 2 ;;
  esac
done
[ ${#abis[@]} -gt 0 ] || abis=(arm64-v8a x86_64)

[ -f "$mupdf/Makefile" ] || {
  echo "third_party/mupdf is empty. Run: git submodule update --init --recursive" >&2; exit 1; }

# The Makefile regenerates generated/*.c (some of which upstream tracks), which would leave the submodule
# "modified" in the parent repo. The objects are already built, so restore the pinned state of tracked files.
# Also drop a half-staged lib directory and, after a failed --clean build, put the previous objects back.
# Runs on every exit, success or failure, and keeps the real exit code.
staging=()
aside_obj=""
on_exit() {
  local rc=$?
  git -C "$mupdf" checkout -q -- generated 2>/dev/null || true
  git -C "$mupdf" update-index -q --refresh >/dev/null 2>&1 || true
  if [ ${#staging[@]} -gt 0 ]; then rm -rf "${staging[@]}"; fi
  if [ -n "$aside_obj" ] && [ -d "$aside_obj.old" ]; then
    rm -rf "$aside_obj"
    mv "$aside_obj.old" "$aside_obj"
  fi
  exit "$rc"
}
trap on_exit EXIT

# --- normalise Windows paths ------------------------------------------------------------------------
# A Windows-form path (C:\Users\...\sdk), as inherited from the user environment, reaches make's /bin/sh
# and loses its backslashes. Convert to mixed form (C:/Users/.../sdk), which bash, make and clang all accept.
to_fwd() {
  if [ -z "$1" ]; then printf '%s' ""; return; fi
  if command -v cygpath >/dev/null 2>&1; then cygpath -m "$1"; else printf '%s' "${1//\\//}"; fi
}
ANDROID_NDK_HOME="$(to_fwd "${ANDROID_NDK_HOME:-}")"
ANDROID_SDK_ROOT="$(to_fwd "${ANDROID_SDK_ROOT:-}")"
ANDROID_HOME="$(to_fwd "${ANDROID_HOME:-}")"

# --- locate the NDK ---------------------------------------------------------------------------------
ndk="${ANDROID_NDK_HOME:-}"
if [ -z "$ndk" ]; then
  sdk="${ANDROID_SDK_ROOT:-${ANDROID_HOME:-}}"
  [ -n "$sdk" ] || { echo "Set ANDROID_NDK_HOME, or ANDROID_SDK_ROOT/ANDROID_HOME." >&2; exit 1; }
  [ -d "$sdk/ndk" ] || { echo "No NDK under $sdk/ndk. Install one: sdkmanager \"ndk;28.2.13676358\"" >&2; exit 1; }
  newest="$(ls -1 "$sdk/ndk" | sort -V | tail -n 1)"
  [ -n "$newest" ] || { echo "No NDK under $sdk/ndk." >&2; exit 1; }
  ndk="$sdk/ndk/$newest"
fi
[ -d "$ndk/toolchains/llvm/prebuilt" ] || { echo "Not an NDK: $ndk" >&2; exit 1; }
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) host="windows-x86_64"; exe=".exe" ;;
  Darwin)               host="darwin-x86_64";  exe="" ;;
  *)                    host="linux-x86_64";   exe="" ;;
esac
tc="$ndk/toolchains/llvm/prebuilt/$host"
[ -d "$tc" ] || { echo "No toolchain for host $host in $ndk" >&2; exit 1; }
ndk_version="$(basename "$ndk")"
echo "NDK: $ndk ($ndk_version), API $api, build=$build"

# GNU make: prefer the NDK's own (always present on Windows), else the system one.
if [ -x "$ndk/prebuilt/$host/bin/make$exe" ]; then
  make_bin="$ndk/prebuilt/$host/bin/make$exe"
elif command -v make >/dev/null 2>&1; then
  make_bin="$(command -v make)"
else
  echo "No GNU make found (NDK prebuilt or PATH)." >&2; exit 1
fi

jobs="$(nproc 2>/dev/null || echo 4)"

# MuPDF's Makefile writes generated font/hyphenation sources to third_party/mupdf/generated/. Upstream only
# ignores part of that directory (generated/resources/hyphen/ is not), which would leave the submodule dirty.
# Ignore the whole directory in the submodule's local (unversioned) exclude file.
exclude="$(git -C "$mupdf" rev-parse --git-path info/exclude)"
case "$exclude" in /*|[A-Za-z]:*) ;; *) exclude="$mupdf/$exclude" ;; esac
mkdir -p "$(dirname "$exclude")"
grep -qxF '/generated/' "$exclude" 2>/dev/null || echo '/generated/' >> "$exclude"

# Minimal fonts, same switches as the Windows build. -fPIC: these archives are linked into a shared object.
xcflags="-fPIC -DTOFU_CJK_EXT -DTOFU_EMOJI -DTOFU_HISTORIC"

for abi in "${abis[@]}"; do
  case "$abi" in
    arm64-v8a) triple="aarch64-linux-android" ;;
    x86_64)    triple="x86_64-linux-android" ;;
    *) echo "unsupported ABI: $abi (supported: arm64-v8a x86_64)" >&2; exit 2 ;;
  esac
  target="${triple}${api}"
  # OUT is relative to third_party/mupdf: drive letters in make targets are fragile on Windows.
  out_rel="../../native/prebuilt/obj/android-$abi"
  out_abs="$root/native/prebuilt/obj/android-$abi"
  dest="$root/native/prebuilt/android/$abi"
  new_dest="$root/native/prebuilt/android/$abi.new"
  if [ "$clean" = 1 ]; then
    # Move the old objects aside (on_exit puts them back if the build fails) and build into an empty OUT.
    # Building in place, not in a renamed temp dir, keeps the paths inside make's .d files correct.
    # A run killed mid-build left the only good objects in .old: restore them before moving aside again.
    if [ -d "$out_abs.old" ]; then rm -rf "$out_abs"; mv "$out_abs.old" "$out_abs"; fi
    if [ -d "$out_abs" ]; then mv "$out_abs" "$out_abs.old"; fi
    aside_obj="$out_abs"
  fi
  mkdir -p "$out_abs"

  echo "== MuPDF $abi ($target) =="
  # OS=android: the host OS (e.g. Windows_NT from the environment) must not select host-specific rules.
  # HAVE_* =no: do not probe the host with pkg-config; we only build the libraries (target 'libs').
  (cd "$mupdf" && "$make_bin" -j"$jobs" libs \
      OS=android build="$build" OUT="$out_rel" \
      CC="$tc/bin/clang$exe --target=$target" \
      CXX="$tc/bin/clang++$exe --target=$target" \
      AR="$tc/bin/llvm-ar$exe" RANLIB="$tc/bin/llvm-ranlib$exe" \
      HAVE_GLUT=no HAVE_X11=no HAVE_LIBCRYPTO=no HAVE_OBJCOPY=no \
      XCFLAGS="$xcflags")

  # The build succeeded. Stage the libs next to dest, then swap them in.
  staging+=("$new_dest")
  rm -rf "$new_dest"
  mkdir -p "$new_dest"
  cp -f "$out_abs/libmupdf.a" "$out_abs/libmupdf-third.a" "$new_dest/"
  # Swap with the old libs kept until the new ones are in place.
  rm -rf "$dest.prev"
  if [ -d "$dest" ]; then mv "$dest" "$dest.prev"; fi
  if ! mv "$new_dest" "$dest"; then
    if [ -d "$dest.prev" ]; then mv "$dest.prev" "$dest"; fi
    echo "could not install $dest" >&2; exit 1
  fi
  rm -rf "$dest.prev"
  if [ "$clean" = 1 ]; then rm -rf "$out_abs.old"; aside_obj=""; fi
  echo "-> $dest: $(ls "$dest" | tr '\n' ' ')"
done

echo "NDK $ndk_version, API $api: done."
