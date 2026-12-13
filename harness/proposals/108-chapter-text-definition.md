# Proposal (from T108): amend the chapter-text definition in docs/modules/libreader.md

**Status:** APPLIED 2026-12-14 to docs/modules/libreader.md (phase 1 close). Was: proposed, not blocking: T108 shipped without editing the FINAL spec, and `libreader.h` is unchanged.

## What the spec says now
`docs/modules/libreader.md` § Internal design, "Text":
> For reflowable docs, chapter text = concatenation of its pages' text in layout order (stable across layouts
> because it comes from the same HTML flow). **Verify this stability in ticket 108.**

## What T108 found
Plain concatenation is **not** stable. MuPDF (source/html/html-layout.c) drops the space at a line break when it
draws, and draws U+00AD only where a soft hyphen breaks a line. Within a single layout, a wrap at a space looks the
same as a wrap after "-", after an em dash or between CJK characters. So which whitespace ends up in the text
depends on where lines break, which depends on font size and page width.

## What T108 implemented (lr_text.c header comment)
- **Content:** every drawn character except whitespace and U+00AD. Its order is the same in every layout, and
  per-page checks verify this on every call.
- **Separators** (`' '` / `'\n'`) come from a reference layout:
  - fixed-layout documents use the page itself;
  - reflowable documents use a second `fz_document` laid out at 100000×100000 pt with publisher CSS only.
- **Page glyphs:**
  - each glyph maps to a chapter offset by its content index;
  - separators are reported as glyphs with empty boxes, so a chapter's page glyphs spell its text exactly.

## Proposed wording
Replace the sentence quoted above with:
> Chapter text = the chapter's drawn characters minus whitespace and U+00AD, in flow order, joined by `' '`/`'\n'`
> separators taken from a reference layout (fixed docs: the page; reflowable: a second instance laid out with
> very wide/tall pages and publisher CSS only). `lr_page_text_get` maps the current layout's characters onto it by
> index and fails with LR_E_INTERNAL if they do not match. Separator glyphs have an empty box.
> User CSS must not change what is drawn.

Other departures from the same "Text" paragraph that the wording should cover (found in T108 review):
- Page glyphs come from the cached display list (`fz_new_stext_page_from_display_list`), not `fz_new_stext_page_from_page`.
- `FZ_STEXT_CLIP` is off for reflowable documents.
- The reference `fz_document` reopens the book by `doc->path`, so the path must stay valid while the document is open.
  On Android with SAF (DESIGN §7.2), an fd path or a temporary copy that goes away would make every reflowable
  `pageText` fail with LR_E_INTERNAL. T107/the import tickets must open books from a stable app-private copy.
- The chapter-text cache is capped at 4 chapters (count, not MB), like the display-list cache (8). An MB cap or an
  explicit exception to the "caches MB-capped" rule is needed.

Also consider (owner/ADR level): anchors synced between devices assume the same MuPDF build and fonts on every
platform, because a reference line longer than ~16k characters wraps at a font-dependent point.
