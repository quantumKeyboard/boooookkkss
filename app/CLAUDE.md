# app/ — scoped rules

- Feature-first folders: `lib/features/<feature>/` (home, library, detail, reader, vault, stats, search, settings).
- State with Riverpod. No business logic in widgets; it lives in `packages/domain` or controllers.
- **All colours, fonts, radii, shadows, gradients come from `packages/design_system`.** No hex literals here.
- Adaptive: Android → floating tab bar + sheets; Windows → sidebar + side panels. Decide by platform + width, not by `Platform.isX` scattered around (use one `FormFactor` provider).
- The reader is calm: no gradients, minimal motion, teal only for vocab underlines and the size slider.
- Every screen gets a widget test; designed screens get golden tests compared with `docs/design/mockups/`.
- Never call FFI or file IO on the UI isolate.
