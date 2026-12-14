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
| `one-chapter.epub` | `tool/make_fixtures.py one-chapter` — `pride-and-prejudice.epub`'s spine joined into one XHTML (no images, ids or links) | Public domain (Project Gutenberg text) |

Notes
- Project Gutenberg does not reliably offer FB2, so `story.fb2` is generated.
- Generated files are deterministic (fixed timestamps, document IDs).
- The Gutenberg Pride and Prejudice EPUB renders the first letter as a drop cap (`I T is a truth…`), so the expected phrase starts at "is a truth".
- Downloads are the Gutenberg "noimages" variants as served on 2026-12-12; `check` guards against HTML error pages.

## SHA-256

`make_fixtures.py check` verifies these. If a fixture is deliberately regenerated, update its line in the same commit.

```
cb0d439ee71c4a14f18249759ad5bf1f753b201a298ccb0b10b53536bf5818b6  pride-and-prejudice.epub
625ab7b2388bfdc2252f4154a03469258788c77caa62aeb9727e08d4c55800fa  alice-in-wonderland.epub
c6de8f83459904177eac2623aa653ef57483ed6968078c8fc3d3171f20e06408  alice-in-wonderland.mobi
c7a8ad37832279cee266969172ddb8db64820ec5ca4528d1d90f7f21173f1f3a  corrupt.epub
3b2bfe9fb84028a2c13c7f8db41ba5a71578e961fa874e9e2d22a081b945d0a1  text-outline.pdf
144edf15ddcb0c7477ebc00a4e01052a0796e4182f2f48f950183bc1cfd9001d  scanned.pdf
3506aff907b0f6d4c446391a194e46d0147ad0048defe799159e5d97000e2671  password.pdf
c6ce802ded12599c4c2298832329fa42c359f449b82f4dfd0b45471b542b127e  comic.cbz
dad296508a0d4f1eecf3fd5eba23dad8e4b0aa056057180f7d2d748ea04a8b62  story.fb2
2735dcf3a173f49a0f19d900a74aadfa891a12668ce67c76df7362c5eda4c485  one-chapter.epub
```
