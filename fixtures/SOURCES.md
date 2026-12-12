# Fixture sources

Every file is public domain or self-generated (CC0). Each is < 5 MB. Fetch/generate with:

```bash
bash tool/fetch_fixtures.sh                # downloads (network)
python tool/make_fixtures.py generate      # self-generated files
python tool/make_fixtures.py corrupt       # corrupt.epub (needs alice-in-wonderland.epub)
python tool/make_fixtures.py check         # validates everything against expected.json
```

| File | Source | Licence |
|---|---|---|
| `pride-and-prejudice.epub` | https://www.gutenberg.org/ebooks/1342 (EPUB, no images) — long novel | Public domain (Jane Austen, 1813); Project Gutenberg licence applies to the trademark only |
| `alice-in-wonderland.epub` | https://www.gutenberg.org/ebooks/11 (EPUB, no images) — short book, 12-chapter TOC | Public domain (Lewis Carroll, 1865) |
| `alice-in-wonderland.mobi` | https://www.gutenberg.org/ebooks/11 (Kindle/MOBI, no images) | Public domain |
| `corrupt.epub` | `tool/make_fixtures.py corrupt` — first half of `alice-in-wonderland.epub` (central directory missing) | Public domain (derived) |
| `text-outline.pdf` | `tool/make_fixtures.py generate` — 3 pages, Helvetica, `/Outlines` tree | CC0 (original text) |
| `scanned.pdf` | `tool/make_fixtures.py generate` — 3 image-only pages (no fonts, no text operators) | CC0 |
| `password.pdf` | `tool/make_fixtures.py generate` — RC4-40 standard security handler; user password `fixture` | CC0 |
| `comic.cbz` | `tool/make_fixtures.py generate` — 5 generated 200x300 PNGs | CC0 |
| `story.fb2` | `tool/make_fixtures.py generate` — generated FictionBook 2 document | CC0 |

Notes
- Project Gutenberg does not reliably offer FB2, so `story.fb2` is generated.
- Generated files are deterministic (fixed timestamps, document IDs).
- The Gutenberg Pride and Prejudice EPUB renders the first letter as a drop cap (`I T is a truth…`), so the expected phrase starts at "is a truth".
- Downloads are the Gutenberg "noimages" variants as served on 2026-12-12; `check` guards against HTML error pages.
