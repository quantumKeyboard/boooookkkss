# Proposal (Phase 3 kickoff, applied by T303): `layoutSignature` takes the page height

**Status:** APPROVED 2026-12-14 by the owner in the Phase 3 chat. To be applied by ticket 303.

## The problem
`layoutSignature` (domain, FINAL) hashes font, size, width, line spacing, margins and theme CSS. ADR 0009 paginates at
the **viewport** size, so a page-offset table also depends on the page height: two windows of the same width but
different heights would share a `layout_cache` key and read each other's tables.

## Change
`docs/modules/domain.md` and `packages/domain/lib/src/hashing.dart`:
```dart
String layoutSignature({required String fontFamily, required double fontSize, required double width,
                        required double height, required double lineSpacing, required double margins,
                        required String themeCss});
```
Encoding tag becomes `ls2`; `height` is written right after `width`. Nothing has been persisted under `ls1`, so no
migration is needed. Existing tests are updated to the new encoding.
