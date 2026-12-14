# Proposal (from T511): chapter text keeps U+200B as its own separator

**Status:** OPEN, for the owner (not blocking: T511 ships `displayQuote`, which fixes Chinese and Japanese without it).

## The problem
Chapter text (proposal 108, `docs/modules/libreader.md` "Text") drops every whitespace character and joins the drawn
characters with `' '` or `'\n'`. `lr_text_is_space` (`native/libreader/src/lr_text.c`) counts U+200B ZERO WIDTH SPACE
as whitespace, so a ZWSP becomes `' '`. Publishers put ZWSP between words in Chinese, Japanese and especially **Thai**
(no spaces between words; ZWSP marks line-break opportunities). A highlight's quote and the Markdown export then show
spaces the book never showed.

`displayQuote` (packages/annotations) drops a `' '` between two Han/Hiragana/Katakana characters, which fixes CJK
because those scripts never use real spaces inside a sentence. **Thai cannot be fixed that way**: a real space
separates phrases in Thai and must be kept, and in chapter text it is the same `' '` as a ZWSP.

## Change
In `lr_text.c`, a third separator level `SEP_ZW` for U+200B (and U+2060 WORD JOINER, U+FEFF) emitted as U+200B in chapter
text, below `SEP_SPACE` (a real space next to a ZWSP wins). The `libreader.md` text definition says "joined by
`' '`/`'\n'`/U+200B separators". Separator glyphs still have empty boxes, so drawing and anchors work as now.

`displayQuote` then drops U+200B, and the CJK rule can stay or go.

## Cost and risk
- Changes chapter text, so every stored anchor in a book with ZWSPs moves by 0 units (same count: one separator unit
  either way). Offsets do not change; only the separator character does. Stored quotes in such books would hold `' '`
  where the new text has U+200B: `quoteMatches` would need to treat U+200B as whitespace (it already does via
  `isTextSpace`), so verification still passes. No migration.
- Search (`lr_find`) folds whitespace; U+200B must fold the same way (one line in `lr_find.c`).
- A FINAL-contract edit (`libreader.md` text definition); `libreader.h` is unchanged.

## Recommendation
Apply it in Phase 6 or 8 together with a Thai fixture (none exists yet; the CJK fixture has no ZWSP either). Until then,
Thai exports show a space where the book had a ZWSP.
