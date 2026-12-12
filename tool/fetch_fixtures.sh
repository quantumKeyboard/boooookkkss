#!/usr/bin/env bash
# Downloads the public-domain fixtures (Project Gutenberg, no-images variants) into fixtures/.
# Then: python tool/make_fixtures.py generate && python tool/make_fixtures.py corrupt && python tool/make_fixtures.py check
set -euo pipefail
cd "$(dirname "$0")/.."
curl -fL -o fixtures/pride-and-prejudice.epub https://www.gutenberg.org/ebooks/1342.epub.noimages
curl -fL -o fixtures/alice-in-wonderland.epub https://www.gutenberg.org/ebooks/11.epub.noimages
curl -fL -o fixtures/alice-in-wonderland.mobi https://www.gutenberg.org/ebooks/11.kindle.noimages
ls -la fixtures
