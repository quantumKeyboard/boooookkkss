# Module: design_system

**Status:** FINAL · **Path:** `packages/design_system/` · **Depends on:** Flutter only

## Responsibility
Tokens, typography, app chrome theme, reader themes (as data), components, golden tests, and a gallery.
Every screen in `app/` uses these; no raw colours or font names in `app/`.

## Contents
- `tokens.dart`: colours from DESIGN §6.1, radii (sheet 28, card 16, pill 28, button 999), spacing scale (4-pt),
  shadows (cover soft shadow; neubrutalist offset shadow 4/4 in `tealDeep`), durations/curves.
- `gradients.dart`: `brand` (`#5EEAD4 → #14B8A6 → #0B3B38`), `hero(Color cover)` (cover → ink).
- `typography.dart`: Oswald (display), Cormorant Garamond (section caps), Manrope (body); reader font list.
  Fonts bundled as assets with OFL licence files.
- `app_theme.dart`: `ThemeData` for dark chrome (+ light variant stub).
- `reader_themes.dart`: `ReaderTheme {id, name, background, text, headerBand, accent, surface, isDark}` × 6 (DESIGN §6.4)
  and `toUserCss(ReaderTheme, ReaderTypography)` producing MuPDF user CSS.
- Components: `RoundIconButton` (translucent), `ContinuePill`, `BottomSheetSurface`, `SectionCaps`,
  `OrnamentDivider(icon)`, `GradientProgressBar`, `Ribbon`, `CoverCard`, `StatTile` (neubrutalist),
  `FloatingTabBar` (+ separate search button), `SideNav` (desktop).
- Icons for ornaments (spectacles, open book, quill, bookmark): simple stroke `CustomPainter`s, original designs.

## Tests
Golden tests for every component in dark chrome (and Ink + Paper reader themes where relevant),
compared against `docs/design/mockups/` by the owner at M2. `gallery/` example app shows all components.
