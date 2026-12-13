#!/usr/bin/env bash
# Measurements behind ADR 0009 (tall-page continuous layout vs paged + page-offset table).
#   bash native/scripts/bench_layout.sh            # build lr_bench (Release) and run every configuration
# Output: one block of key=value lines per configuration, also saved under native/libreader/build/bench/.
set -euo pipefail
cd "$(dirname "$0")/../.."

cmake -S native/libreader -B native/libreader/build -DLR_BUILD_TESTS=ON >/dev/null
cmake --build native/libreader/build --config Release --target lr_bench >/dev/null
BENCH=native/libreader/build/tests/Release/lr_bench.exe
[ -x "$BENCH" ] || BENCH=native/libreader/build/tests/lr_bench
OUT=native/libreader/build/bench
mkdir -p "$OUT"

EPUB=fixtures/pride-and-prejudice.epub   # largest EPUB fixture
# No fixture has a long chapter: the same text as ONE chapter, a <p> per paragraph (ONE = a book without a chapter
# split) and as .txt (MuPDF makes it one <pre> block: one giant text run).
ONE="$OUT/pride-and-prejudice-one-chapter.epub"
TXT="$OUT/pride-and-prejudice-one-chapter.txt"
"$BENCH" makeepub "$EPUB" "$ONE"
"$BENCH" maketxt "$EPUB" "$TXT"

run() { # name book w h font
  local name=$1; shift
  echo "== $name ($*)"
  "$BENCH" run "$@" | tee "$OUT/$name.txt"
}

# Phone-ish (400 pt wide, 12 pt) and desktop-ish (700 pt wide, 14 pt).
run phone-paged         "$EPUB" 400 700     12
run phone-tall-1e5      "$EPUB" 400 100000  12
run phone-tall-1e6      "$EPUB" 400 1000000 12
run phone-3000          "$EPUB" 400 3000    12  # "bounded tall": a few screens per page
run desktop-paged       "$EPUB" 700 900     14
run desktop-tall-1e5    "$EPUB" 700 100000  14
run one-phone-paged     "$ONE"  400 700     12
run one-phone-3000      "$ONE"  400 3000    12
run one-phone-tall-1e5  "$ONE"  400 100000  12
run one-phone-tall-1e6  "$ONE"  400 1000000 12
run txt-phone-paged     "$TXT"  400 700     12
run txt-phone-3000      "$TXT"  400 3000    12
run txt-phone-tall-1e5  "$TXT"  400 100000  12
run txt-phone-tall-1e6  "$TXT"  400 1000000 12
