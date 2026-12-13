# Design inspirations

The owner's design notes, received 2026-12-13. **No mockups, screenshots or other design docs will come.**
Phase 2 builds `docs/design/VISUAL_SPEC.md` from `docs/DESIGN.md` §4–§6 plus this file; goldens are
reviewed against VISUAL_SPEC, not against images. Ticket 201's "mockups present" check no longer applies.

The named apps are references for mood and structure only. Do not copy their assets, icons or exact layouts.

Where the notes were unclear, the supervisor picked an answer. Each pick is marked **Pick:** so the owner
can reopen it. If this file and DESIGN disagree, DESIGN wins (it is FINAL); raise a proposal instead.

## Sources
| Area | Reference |
|---|---|
| Library, book detail, home, stats | PocketShelf (iOS) |
| Navigation | Apple Books |
| Reader | a cream, serif reading UI |

## Reader
- Calm. A slightly darker header band (the theme's `header band` colour), bold sans title, only two icons: `A` (opens the sheet) and `×` (close).
  - **Pick:** title in Manrope 700, ~17 sp, single line with ellipsis.
- The header **hides on scroll / page turn** and comes back on a tap in the centre of the page. Fade only (DESIGN §6.7).
- Body: large serif, generous line height, first-line indent, wide margins.
  - **Pick:** defaults Literata 20 sp, line height 1.6, first-line indent 1.5 em, no extra paragraph gap, side margins 28 dp on phone and a 680 px max text column on desktop.
- "Cream" reference: realised by the **Paper** theme. **Pick:** the default stays **Ink** as DESIGN §6.4 says; Paper is the default *light* theme for the sun/moon toggle.
- Sheet (rounded top, 28 px):
  - Row 1: sun/moon light/dark toggle, then the horizontal font row (selected at full contrast, others dimmed), then the size slider (small T → large T, with ticks).
  - Row 2: line spacing and margins **only**.
- Teal appears in the reader **only** in vocab dotted underlines and the size slider. No gradients.

## Navigation
### Android
- Floating 4-tab bar: **Home · Library · Vault · Stats** (`surface2`, fully rounded, inset from the screen edges).
- **Search** is a separate circular button to the right of the bar.
- **Settings** at top right.
  - **Pick:** a round translucent gear button at top right on Home, Vault and Stats. On Library the top-right spot is the pill (below), so Settings is an entry in its `…` menu.
- **Continue-reading pill** floats above the tab bar on every top-level screen: cover thumbnail, title in condensed caps (Oswald), the line "CONTINUE READING FROM PAGE 22", a round play button, and a **teal glow** (brand gradient, blurred) behind it.
  - **Pick:** hidden when no book is in progress. For reflowable books the page number is the page in the current layout. Tap anywhere on the pill or the play button opens the reader at the saved location.

### Windows
- The same four destinations as a **left sidebar**, Search and Settings in it too, with the **shelves listed below** Library.
- **Pick:** the continue-reading pill sits at the bottom of the content area (DESIGN §5), not in the sidebar.

## Library
- 2-column grid (phone) of **large covers with soft shadows**. Desktop: same look, more columns.
  - **Pick:** desktop column count from a ~180 px minimum cover width.
- In-progress books carry a **teal-gradient ribbon** on the cover; a small `%` sits below the cover.
- Sections: **Currently Reading** first, then one section per shelf (headings in Cormorant Garamond caps).
  - **Pick:** books in no shelf (directly under a watched root) go in a last section named after that root.
- Top bar: an icon on the left, a pill on the right holding `…` and `+`.
  - **Pick:** the left icon is the brand logo mark (from `app/assets/brand/`). `+` adds books or a watched folder; `…` holds sort, view options and Settings.

## Book detail
- Hero in the cover's **dominant colour fading to black** (`ink`), cover **peeking from the top**.
  - **Pick:** the cover is centred in the hero and the sheet's rounded top overlaps its lower edge.
- **Bold condensed uppercase** title and author (Oswald; author smaller, `textLo`).
- One **big round Continue button**. **Pick:** teal fill, play icon, 64 dp, sitting on the hero/sheet edge.
- Dark sheet (`surface`) in this order:
  1. **PROGRESS** + %, teal-gradient bar, "X hours remaining, based on N reading sessions" (DESIGN's fuller wording "X hours Y minutes remaining · based on N reading sessions" wins). **Pick:** with no sessions yet, show "Not started" instead.
  2. Ornamental divider (spectacles).
  3. **WHERE YOU LEFT OFF**.
  4. Ornamental divider (open book).
  5. Links: notes ›, highlights ›, vocab from this book ›.
- Section labels in Cormorant Garamond caps.

## Home
PocketShelf-style; contents per DESIGN §5 (large continue card, recent books, streak, recent highlights).
**Pick:** that order, top to bottom, same cover and divider language as Library and detail.

## Stats
Dark soft neubrutalism: `surface` tiles, **2 px `#2A2F2E` (`line`) borders**, **deep-teal offset shadows** (`tealDeep`), teal heatmap, Oswald numbers.
**Pick:** shadow offset 4 dp right and down, no blur; tile radius 12 dp.

## Vault
**Minimal word cards.** **Pick:** word in Cormorant Garamond semibold, definition in Manrope `textHi`, synonyms and source sentence in `textLo`, book title small at the bottom; `surface` card, 1 px `line` border, no shadow.

## Type
| Role | Font |
|---|---|
| Display (titles, pill, big numbers) | Oswald, fallback Barlow Condensed |
| Section headings | Cormorant Garamond caps |
| UI body | Manrope |

Matches DESIGN §6.2; reader fonts are as listed there.
