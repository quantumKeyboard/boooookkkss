# Module: design_system

**Status:** FINAL · **Path:** `packages/design_system/` · **Depends on:** Flutter only

## Responsibility
Tokens, typography, app chrome theme, reader themes (as data), components, golden tests, and a gallery.
Every screen in `app/` uses these; no raw colours or font names in `app/`.

## Contents
- `tokens.dart`: colours from DESIGN §6.1, radii (sheet 28, card 16, pill 28, button 999, stat tile 12, cover 8), spacing scale (4-pt),
  shadows (cover soft shadow; neubrutalist offset shadow 4/4 in `tealDeep`), durations/curves.
- `gradients.dart`: `brand` (`#5EEAD4 → #14B8A6 → #0B3B38`), `hero(Color cover)` (cover → ink).
- `typography.dart`: Oswald (display), Cormorant Garamond (section caps), Manrope (body); reader font list.
  Fonts bundled as assets with OFL licence files.
- `app_theme.dart`: `ThemeData` for dark chrome (+ light variant stub).
- `reader_themes.dart`: `ReaderTheme {id, name, background, text, headerBand, accent, surface, isDark}` × 6 (DESIGN §6.4)
  and `toUserCss(ReaderTheme, ReaderTypography)` producing MuPDF user CSS.
  - **Rule: theme and user CSS style the page; they never change WHAT is drawn.** No `display:none`, no
    generated content (`::before`/`::after`/`content:`), no `text-transform`, nothing that adds, removes or recases
    text. libreader's page text (the chapter-text definition, T108) is computed from the same layout, so a CSS that
    changes the drawn text makes it fail. `toUserCss` is tested for this (T203).
- Components: `RoundIconButton` (translucent), `ContinuePill`, `BottomSheetSurface`, `SectionCaps`,
  `OrnamentDivider(icon)`, `GradientProgressBar`, `Ribbon`, `CoverCard`, `StatTile` (neubrutalist),
  `FloatingTabBar` (+ separate search button), `SideNav` (desktop).
- Icons for ornaments (spectacles, open book, quill, bookmark): simple stroke `CustomPainter`s, original designs.

## Tests
Golden tests for every component in dark chrome (and Ink + Paper reader themes where relevant).
Goldens are approved images, checked by the owner at M2 against `docs/design/VISUAL_SPEC.md` (there are no mockups).
`gallery/` example app shows all components. Material widgets come from `package:material_ui/material_ui.dart`.

## Stats components (addendum, after M7, owner-approved)
Additive; nothing above changes. `BarChart` (vertical brand-gradient bars on a `line` baseline, optional top gridline label, axis
labels every Nth bar, hover or tap shows the bar's tooltip under the chart, a caption when none, an empty text), `SegmentedChips<T>`
(48 dp hit area, 40 dp pill, `line` border, teal-tinted selected fill; keys `'$keyPrefix.$label'`), later `LineChart` (T746).
Tokens only; golden-tested (`bar_chart`, `bar_chart_24h`, `segmented_chips`); shown in the gallery.
