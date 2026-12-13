# VISUAL_SPEC — what boooookkkss looks like

**Status:** ACCEPTED by the owner 2026-12-14 (ticket 201); Q1–Q6 answered below. **There are no mockups.** This file is the visual reference: the
component tickets (202–207) build to it, goldens are *approved images* checked against it, and at M2 the owner
confirms the gallery and the shell against it (F-DS-04's "approved mockups" step means this file).

Sources, in order of authority: `docs/DESIGN.md` §4–§6 (FINAL, wins any conflict) → `docs/design/INSPIRATIONS.md`
(its **Pick:** lines) → the logo in `app/assets/brand/` → the **Pick (VS)** lines below, which are new decisions made
while writing this file. Every **Pick (VS)** is reopenable; the ones I most need an answer on are collected in
"Questions for the owner" at the end.

Conventions
- Units are dp (logical px). Phone reference size **412 × 915**; desktop reference **1440 × 900**.
- Colours are **token names** (DESIGN §6.1). `textHi α0.12` means that token at 12 % opacity. No other hex appears in
  this file except the reader-theme table (§4) and the logo colours (§1).
- Type roles are named in §2; screens refer to roles, never to raw font names or sizes.
- Icons: Material outlined icons, 24 dp (20 dp inside small controls), colour `textHi` active / `textLo` quiet.
  The four ornament icons are original strokes (§3.8).

---

## 1. Brand assets

`app/assets/brand/logo x2.png` — 1132 × 1523 px (aspect 0.743). A book seen from the front: a thick spine on the
left, the word "boooookkkss" set as chunky block letters (BOO / OOO / KKK / SS) and one rule beneath.

| Part | Colour | Note |
|---|---|---|
| Tile / background | `#0F6F6A` | A dull teal, **not** a palette token. Asset-only; no UI element uses it. |
| Glyph (spine, letters, rule) | `#050808` | Near-black, ≈ `ink`. Asset-only. |

- On `ink` the logo reads as a **teal tile**, not as glyphs: the black glyph vanishes into the background if the tile
  is removed. So everywhere the logo appears it appears **as the whole tile**, corners rounded to 12 % of its width.
- **Library top bar mark:** the tile at 28 × 38 dp, radius 6. (Letters are texture at this size, which is fine.)
- **Android icon:** adaptive, background solid `#0F6F6A`, foreground the glyph only (teal keyed out to transparent),
  scaled to fit the 66 dp safe zone of the 108 dp canvas. Monochrome layer = the glyph.
- **Windows icon:** `.ico` with 256/64/48/32/16; the whole tile on a transparent square canvas, tile height = 92 % of the
  canvas, radius 22 % of the tile width, centred.
- **Splash (both):** `ink` background, the whole tile 120 dp tall centred, radius 12 % of width. No text, no spinner.
  Android 12+ system splash: background `ink`, icon = adaptive foreground on the `#0F6F6A` circle.
- Wordmark where text is used (Windows sidebar): "boooookkkss", always lowercase, role `wordmark`.

## 2. Foundations

### 2.1 Colour roles (all from §6.1)
| Use | Token |
|---|---|
| App background | `ink` |
| Sheets, cards, sidebar | `surface` |
| Raised: tab bar, pill, top-bar pill, search field | `surface2` |
| Borders, dividers, track of progress bars | `line` |
| Primary accent, play/Continue button, active indicator | `teal` |
| Active text/icon, highlights | `tealLight` |
| Gradient ends, offset shadows, heatmap low | `tealDeep` |
| Primary text | `textHi` |
| Secondary text, inactive icons | `textLo` |
| Translucent round icon buttons | fill `textHi α0.12`, icon `textHi` |
| Pressed overlay | `textHi α0.08` |
| Disabled | content at α0.38 |

### 2.2 Type roles
| Role | Font | Weight | Size / line | Notes |
|---|---|---|---|---|
| `displayXL` | Oswald | 600 | 40 / 44 | caps; Home continue card, detail title on desktop |
| `display` | Oswald | 600 | 28 / 32 | caps; detail title (phone), screen titles |
| `statNumber` | Oswald | 700 | 40 / 44 | stat tiles, tabular figures |
| `pillTitle` | Oswald | 500 | 16 / 20 | caps, 0.4 tracking |
| `wordmark` | Oswald | 600 | 20 / 24 | lowercase, 0.4 tracking |
| `sectionCaps` | Cormorant Garamond | 700 | 16 / 20 | caps, 2.0 tracking; `textHi` unless noted |
| `vaultWord` | Cormorant Garamond | 600 | 28 / 32 | Vault card headword, not caps |
| `title` | Manrope | 700 | 17 / 24 | reader header, list titles |
| `body` | Manrope | 500 | 15 / 22 | |
| `bodySmall` | Manrope | 500 | 13 / 18 | `textLo` by default |
| `label` | Manrope | 600 | 12 / 16 | `%`, chips, tab labels (11 / 14 in the tab bar) |
| `overline` | Manrope | 700 | 11 / 14 | caps, 0.8 tracking; "CONTINUE READING FROM PAGE 22" |
| reader body | user's reader font | 400 | 20 / 1.6 | first-line indent 1.5 em, no paragraph gap |

Fallback for Oswald: Barlow Condensed. Honour OS text scale up to 1.3 (layouts below must not clip at 1.3).

### 2.3 Spacing, radii, shadows, motion
- Spacing (4-pt): 4 · 8 · 12 · 16 · 20 · 24 · 32 · 40 · 48. Phone screen side padding **20**, desktop content padding **32**.
- Radii: sheet **28** (top corners), card **16**, pill **28**, button **999**, plus two additions — stat tile **12**,
  cover **8** (see Q2).
- Shadows:
  - `coverShadow`: offset (0, 8), blur 20, black α0.45.
  - `coverLift` (pull-out, DESIGN §4.2): offset (0, 16), blur 32, black α0.55, cover rises 10 dp.
  - `neubrutalist`: offset (4, 4), blur 0, `tealDeep`.
  - `pillGlow`: brand gradient, blurred σ 24, α0.45, same shape as the pill, shifted (0, 8). Behind the pill only.
- Motion: fast 120 ms · base 220 ms · slow 360 ms; curve `easeOutCubic`. Library/detail may be expressive (hero
  transition, cover lift, pill glow). Reader: fades only. All motion off under OS "reduce motion" (fades → instant).
- Touch: every control has a ≥ 48 dp hit area even when drawn at 40. Desktop focus ring: 2 dp `tealLight`, offset 2.
- Press: scale 0.98 + pressed overlay (expressive screens only); elsewhere the overlay alone.

---

## 3. Components

### 3.1 RoundIconButton (translucent)
40 dp circle, fill `textHi α0.12`, icon 20 dp `textHi`. Pressed: fill α0.20. Sits on heroes/images so no border.

### 3.2 SectionCaps
`sectionCaps` text; optional trailing count in `label` `textLo`. 32 above, 12 below when it heads a section.

### 3.3 OrnamentDivider(icon)
Row: 1 dp `line` rule · 20 dp ornament, `textLo`, 1.5 stroke · 1 dp `line` rule. Rules flex; 12 dp gaps; 28 vertical margin.

### 3.4 GradientProgressBar
Height 8, radius 4, track `line`, fill brand gradient (`tealLight → teal → tealDeep`, left → right) with the
same 4 radius. Value 0–1; 0 shows the track only. Animates base/easeOutCubic.

### 3.5 Ribbon
Teal-gradient bookmark on the top-right of an in-progress cover: 22 wide, 34 tall, 10 from the right edge, flush to
the cover's top edge, swallow-tail notch 8 deep at the bottom. Brand gradient top → bottom (`tealLight → tealDeep`).

### 3.6 CoverCard
Cover image, aspect 2 : 3, radius 8, `coverShadow`. Below it, left-aligned, 8 dp gap: `%` in `label` `textLo`
(shown only when in progress). Optional ribbon. No title text on library covers.
- **No cover image (fallback):** `surface2` tile, 1 dp `line` border, title in `pillTitle` centred (max 4 lines) with
  the author in `bodySmall` below. Its "dominant colour" for hero use is `tealDeep`.

### 3.7 ContinuePill
Height 72, radius 28 (token), fill `surface2`, `pillGlow` behind. Inside, 8 dp padding: cover thumb 40 × 56 radius 6 ·
12 gap · column (title `pillTitle` `textHi` one line ellipsis; below it `overline` `textLo`
"CONTINUE READING FROM PAGE 22") · play button 48 dp circle fill `teal`, play icon 24 `ink`.
Whole pill and the button both open the reader. Hidden when no book is in progress.
Phone: inset 16 from the sides, 12 above the tab bar. Windows: bottom of the content area, centred, width
min(560, content − 64), 24 above the bottom edge.

### 3.8 Ornament icons
Original stroke `CustomPainter`s, 20 dp box, 1.5 stroke, round caps: **spectacles** (two circles + bridge + arms),
**open book** (two curved pages + spine), **quill** (feather + nib), **bookmark** (ribbon with notch). Colour `textLo`.

### 3.9 BottomSheetSurface
Fill `surface` (reader: the theme's `surface`), top radius 28, no handle, 24 padding. Scrim `ink α0.5`.

### 3.10 StatTile (neubrutalist)
Fill `surface`, 2 dp `line` border, radius 12, `neubrutalist` shadow, 16 padding. Number `statNumber` `textHi`;
label `label` `textLo`; optional caption `bodySmall`. Tiles keep ≥ 16 dp between them (the shadow needs room).

### 3.11 FloatingTabBar (Android) + search button
Bar: height 64, fill `surface2`, radius 999, inset 16 left, 12 from the search button, 12 above the bottom safe
area. Four equal tabs (Home · Library · Vault · Stats): icon 24 over label 11/14. Active: icon + label `tealLight`,
with a `tealDeep` pill (radius 999) behind the icon+label, 56 × 48. Inactive: `textLo`. Search button: 64 dp circle,
`surface2`, search icon 24 `textHi`. At 412 dp the bar is 304 wide.

### 3.12 SideNav (Windows)
Width **248**, fill `surface`, right border 1 dp `line`. Top to bottom:
1. 16 padding; logo tile 28 × 38 + `wordmark`, 12 gap; 24 below.
2. Search row: 40 high, `surface2`, radius 12, icon + "Search" `bodySmall` `textLo`, "Ctrl K" `label` `textLo` right.
3. Four destinations, 44 high, radius 12, 12 padding, icon 22 + label `body` 600 · 12 gap. Active: fill `surface2`,
   icon + label `tealLight`. Hover: fill `textHi α0.06`.
4. Under Library, **shelves** (flat): a `sectionCaps`-small heading "SHELVES" (12 size, `textLo`), then rows 36 high,
   indented 34, `bodySmall` `textHi`, count right in `label` `textLo`. Name collisions show "Fiction / Classics".
   The list scrolls; the bottom stays pinned.
5. Settings pinned to the bottom, 44 high, same row style.
Content area: `ink`. The sidebar is **fixed at 248 dp** at every window width (owner decision; no icon rail).

---

## 4. Reader themes (data for T203)

DESIGN §6.4 gives background and text. It says each theme also defines **header band, accent, surface** but gives no
values; these are the proposed ones (Pick VS, Q3). Header band is "slightly darker" than the background; accent is
used only for vocab underlines and the size slider; `dim` is the text at α0.45 (unselected fonts, ticks).

| Theme | Background | Text | Header band | Surface (sheet) | Accent | Dark? |
|---|---|---|---|---|---|---|
| Ink (default) | `#141312` | `#E6DFD3` | `#0E0D0C` | `#1E1D1B` | `#14B8A6` (teal) | yes |
| OLED | `#000000` | `#CFC8BC` | `#000000` + 1 dp `#1C1C1C` bottom rule | `#121212` | `#14B8A6` | yes |
| Paper | `#FAF0E4` | `#1C1A17` | `#EFE2D1` | `#F3E7D8` | `#0F766E` | no |
| Sepia | `#F1E3C8` | `#3B2F22` | `#E7D6B6` | `#EBDBBE` | `#0F766E` | no |
| Dusk | `#1E2228` | `#D5D9DF` | `#171A1F` | `#272C34` | `#14B8A6` | yes |
| Moss | `#18201B` | `#D9E2D6` | `#121814` | `#202A23` | `#14B8A6` | yes |

Light themes use the deeper accent for contrast on cream. **Theme and user CSS style the page; they never change
what is drawn** (no `display:none`, generated content or `text-transform`; see `docs/modules/design_system.md`).
Defaults (Pick from INSPIRATIONS): Literata 20, line height 1.6, first-line indent 1.5 em, margins 28 dp (phone),
text column max 680 dp (desktop). Sun/moon toggles between the user's chosen light and dark theme; Paper is the
default light one.

---

## 5. Screens

All top-level screens: background `ink`, safe-area aware, content scrolls under the bottom stack on Android
(bottom padding = tab bar 64 + 12 + 12 + pill 72 + 12 = **172** when the pill shows, **88** when not).

### 5.1 Top bar (Home, Vault, Stats)
56 high. Left: screen title in `display` (caps) at 20 padding. Right: Settings as a RoundIconButton (gear), 16 from
the edge. (Search is the tab bar's separate button on Android; in the sidebar on Windows.)

### 5.2 Library
- Top bar (56): left logo tile 28 × 38 at 20 padding; right a **pill** (`surface2`, 40 high, radius 999) holding two
  40 × 40 icon buttons `…` and `+`. `+` adds books or a watched folder; `…` holds sort, view options, Settings.
- Grid: phone 2 columns, 20 side padding, 16 column gap, 24 row gap. Desktop: columns = floor((width − 64 + 16) / (180 + 16)), covers
  stretch to fill, same gaps.
- Sections: **Currently Reading** first, then one per shelf, then (books in no shelf) one named after the watched root.
  `sectionCaps` header (32 above / 12 below), grid below. In-progress covers carry the Ribbon and the `%` line.
- Pull-out (§4.2 DESIGN): after 1.3 s hover/press-hold the cover rises 10 dp with `coverLift`; release cancels.
- Empty library: centred logo tile 96 tall, `display` "NO BOOKS YET", `bodySmall` hint, a `teal` button "Add books".

### 5.3 Book detail (PocketShelf style)
- Hero: height 420 (+ top safe area). Fill = hero gradient (cover's dominant colour at top → `ink` at the bottom).
  Back and `…` RoundIconButtons at top safe + 8, 16 from the edges.
- Cover **centred**, 148 × 222, radius 8, `coverShadow`, top at safe + 64. Under it, 20 gap: title `display` caps centred
  (max 2 lines, 24 side padding) then author in `pillTitle` caps `textLo`, 4 gap.
- Sheet: `surface`, top radius 28, starts at hero bottom and **overlaps the hero's lower edge** by 28 dp.
  Big round **Continue** button: 64 dp circle, fill `teal`, play icon 28 `ink`, centred, straddling the sheet's top edge
  (32 above, 32 below). Pressed scale 0.96.
- Sheet content, 24 padding, 40 below the button's centre line:
  1. `sectionCaps` "PROGRESS" left, "% " in `display` 20 `textHi` right; GradientProgressBar 12 below;
     `bodySmall` "3 hours 20 minutes remaining · based on 7 reading sessions" 12 below. No sessions: "Not started".
     "All reading sessions ›" as a link row.
  2. OrnamentDivider(spectacles).
  3. `sectionCaps` "WHERE YOU LEFT OFF", then recap text in `body` `textHi`, 12 below (read-only on Windows; empty state
     `bodySmall` "No recap yet").
  4. OrnamentDivider(open book).
  5. Link rows: **Notes ›, Highlights ›, Vocab from this book ›**: 56 high, `body` 600 `textHi`, chevron `textLo`, 1 dp `line`
     between rows (none after the last).
- Desktop: hero and sheet sit in a centred 640 dp column; cover 180 × 270.

### 5.4 Home
Order: **Continue card**, **Recent books**, **Streak**, **Recent highlights**; 32 between blocks.
- Continue card: full width, radius 16, hero gradient fill, 20 padding. Left cover 96 × 144 (radius 8, shadow);
  right: title `displayXL` caps (max 2 lines; phone `display`), `bodySmall` "Page 22 · 43 % · 3 h 20 m left", 16 gap, Continue button
  48 dp circle `teal`, play icon `ink`. (Hidden when nothing is in progress; replaced by a "Add your first book" card.)
- Recent books: `sectionCaps` "RECENT", horizontal row, covers 112 × 168, 12 gap, 20 padding start.
- Streak: a StatTile, number in `statNumber` painted with the brand gradient, label "DAY STREAK", a row of 7 day dots
  (12 dp circles: read = `teal`, not read = `line`).
- Recent highlights: `sectionCaps` "RECENT HIGHLIGHTS"; cards `surface`, 1 dp `line`, radius 16, 16 padding, 3 dp left
  bar in the highlight colour, quote in `body` `textHi` (max 4 lines), book title `label` `textLo` 12 below; 12 between cards.

### 5.5 Reader
- Background = theme background. **Header band**: 56 high (+ safe area) in the theme's header band; title `title`
  (Manrope 700, 17) in the theme text, single line ellipsis, 20 left padding; right: `A` and `×` icon buttons, 48 hit
  area each, no fill. Appears with the sheet on a centre tap, hides on scroll/page turn, **fade only** (120 ms).
- Body: reader typography (§2.2); margins 28 (phone) or a 680 dp centred column (desktop). Vocab words: soft dotted underline,
  1.5 dp, theme accent, dots 1.5 on / 3 off, 2 below the baseline.
- No gradients. Teal only on vocab underlines and the size slider.

### 5.6 Reader sheet
`BottomSheetSurface` in the theme's `surface`, radius 28 top, 20 / 24 padding, nothing else.
- **Row 1** (56 high): sun/moon toggle (40 dp circle, fill theme text α0.12) · 12 · horizontally scrolling font row
  (each name set in its own font, 16; selected = theme text, others = `dim`; 20 gap) · 12 · size control: small `T`
  (14) — slider — large `T` (24). Slider track 4 dp, theme `dim` track, accent fill and thumb (20 dp circle), 7 ticks
  (3 dp dots, `dim`). The slider is one of only two places the accent appears.
- **Row 2** (16 below): **Line spacing** and **Margins** only. Each is a label (`label`, `dim`) over a 3-step segmented
  control (40 high, radius 12, selected fill theme text α0.12). Steps (Pick VS): line height 1.4 / 1.6 / 1.9; margins 16 / 28 / 44.

### 5.7 Vault
Top bar as 5.1. Cards single column (desktop: columns of min 320 dp), 12 gap, 20 padding. Card: `surface`, 1 dp `line`
border, radius 16, 16 padding, **no shadow**. Headword `vaultWord` `textHi`; definition `body` `textHi` 8 below;
synonyms `bodySmall` `textLo` 8 below ("Synonyms: …"); source sentence `bodySmall` `textLo` with a 2 dp `line` bar
on its left and 8 padding; 12 below the book title in `overline` `textLo`, caps. Tabs at the top of the screen:
**Words · Highlights & notes**, `label` chips (selected `surface2` + `tealLight`, unselected `textLo`), plus an Export button.

### 5.8 Stats (soft neubrutalism)
Top bar as 5.1. Phone: 2-column tile grid, 16 gap; desktop: 4 columns, max content 1080. Tiles (StatTile): Streak,
Time this week, Books finished, Pages per hour. Then a wide tile with the **yearly heatmap** and a tile with time per
book (horizontal bars, brand gradient on `line` tracks).
- Heatmap: cells 12 × 12, radius 3, 3 gap, 7 rows; five levels: 0 `line`, 1 `tealDeep`, 2 mix(`tealDeep`,`teal`), 3 `teal`, 4 `tealLight`.
  Month labels `label` `textLo` above. Numbers always `statNumber`.

### 5.9 Search
Top: field 48 high, `surface2`, radius 999, leading search icon `textLo`, text `body` `textHi`, hint "Search books,
highlights, words" `textLo`; clear button when non-empty. Results in groups headed by `sectionCaps` (Books · Highlights ·
Words): book rows are a 48 × 72 cover + title/author; highlight rows as in 5.4; word rows as a Vault card, compact.

### 5.10 Settings (placeholder in M2)
Top bar with back, title `display`. Grouped lists: each group a `surface` card radius 16, rows 56 high with `body` 600
label, `bodySmall` `textLo` value or chevron, 1 dp `line` between rows; group heading `sectionCaps` 24 above.

### 5.11 Shell
- **Android (phone, < 600 dp):** content, then the ContinuePill, then the FloatingTabBar + search button (§3.11). Settings
  is the top-right gear on Home, Vault, Stats and the `…` menu on Library.
- **Windows:** SideNav (§3.12) + content (`ink`, 32 padding) + ContinuePill at the bottom of the content area. Android
  tablets/foldables ≥ 840 dp use the Windows layout (one `FormFactor` provider decides by platform + width).
- Transitions between tabs: fade 120 ms. No shared bottom sheet chrome on the shell.

---

## 6. Golden test conventions
- Surfaces: components on `ink` with 24 padding; screens at 412 × 915 and 1440 × 900, pixel ratio 1.0.
- Real bundled fonts are loaded in every golden (no Ahem blocks).
- Each component shows default / pressed / disabled where they exist; reader components also in Ink and Paper.
- A golden change needs the owner's approval in the chat (compare with this file), never an auto-update.

---

## Owner answers (2026-12-14)

All six accepted as proposed, except Q5 (sidebar stays fixed, no rail). Original questions:

1. **Logo colours.** The logo's teal is `#0F6F6A`, a different colour from the `teal` token (`#14B8A6`), and its glyph is
   near-black. I treat both as asset-only (UI never uses them) and always show the logo as its full tile. OK?
2. **Two radii beyond the FINAL list.** Stat tile 12 (already your INSPIRATIONS pick) and cover 8. Adding them to the
   radii list in `docs/modules/design_system.md` is a small edit to a FINAL spec: OK?
3. **Reader theme extras.** DESIGN §6.4 doesn't give header band, surface or accent values; §4 proposes them. OK, or do you
   want to pick any (Paper's header band and Sepia's surface are the ones to eyeball)?
4. **Detail layout.** INSPIRATIONS says "the sheet's rounded top overlaps its lower edge" without saying whose; I read it as the
   *hero's*, so the title and author sit in the hero under the cover and the Continue button straddles the sheet's top edge. OK?
5. **Windows narrow width.** Sidebar collapse to a 72 dp rail below 840 dp. **Answer: fixed, no rail.**
6. **Tab-bar active state** (a `tealDeep` pill behind the active icon) and **Library mark** (logo tile 28 × 38 at top-left)
   are my choices, not yours. Keep?
