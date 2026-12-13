#!/usr/bin/env bash
# Regenerates packages/reader_ffi/lib/src/bindings.g.dart from native/libreader/include/libreader.h.
#   bash native/scripts/generate_ffi_bindings.sh [path/to/libclang.dll | LLVM install dir]
# ffigen needs libclang. Lookup order: the argument, $LIBCLANG_PATH, `clang` on PATH (ffigen's own lookup),
# then the PyPI `libclang` package of the default Python (`pip install libclang`). The Android NDK and the MSVC
# build tools do not ship libclang; a full LLVM install or VS "C++ Clang tools" does.
set -euo pipefail
cd "$(dirname "$0")/../../packages/reader_ffi"

llvm="${1:-${LIBCLANG_PATH:-}}"
if [ -z "$llvm" ] && ! command -v clang >/dev/null 2>&1; then
  for py in python python3 py; do
    if command -v "$py" >/dev/null 2>&1; then
      llvm="$("$py" -c 'import clang, os; print(os.path.join(os.path.dirname(clang.__file__), "native", "libclang.dll"))' 2>/dev/null || true)"
      [ -n "$llvm" ] && break
    fi
  done
  [ -n "$llvm" ] || { echo "No libclang found. Install LLVM, or: pip install libclang" >&2; exit 1; }
fi

config=ffigen.yaml
if [ -n "$llvm" ]; then
  config=.ffigen.local.yaml                      # same directory, so relative paths keep working
  trap 'rm -f .ffigen.local.yaml' EXIT
  { cat ffigen.yaml; printf "llvm-path:\n  - '%s'\n" "${llvm//\\//}"; } > "$config"
fi

dart run ffigen --config "$config"
dart format lib/src/bindings.g.dart
