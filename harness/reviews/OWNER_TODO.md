# Owner TODO

Items only the owner can do. The supervising session adds to this list as phases finish; tick items off when done.

## From M0
- [ ] Push `main` to GitHub when you want (agents never push).
- [x] Put the logo PNG (1024², SVG too if you have one) in `app/assets/brand/` before Phase 2 (tickets 201, 207).
- [x] Send the design inspirations from the claude.ai chat "rust book reader" over Remote Control; they go into `docs/design/INSPIRATIONS.md`. (done 2026-12-13; no mockups will come)
- [ ] Optional: in a fresh Git Bash, run `cd app && flutter run -d windows` and look at the placeholder window.

## Decided by the supervisor on your behalf (M0 checklist), reopen any you disagree with
- ADR 0002 pin accepted: MuPDF 1.28.7, NDK 28.2, API 26, TOFU_CJK_EXT/EMOJI/HISTORIC font cut.
- tesseract/zxing/barcode libs stay for now; T102 measures binary size and may drop them.
- `Bash(bash tool/*)` and `Bash(python tool/*)` allow rules kept: agents run their own repo scripts.
- Git-guard gaps (D3) fixed in Phase 1 (ticket 112), not accepted as-is.
- minSdk 26 lands with ticket 107.
- `fixtures/SOURCES.md` accepted: Project Gutenberg public domain + CC0 generated files.
- Android device checks before Phase 9 run on the emulator; the S25+ is needed only for the local-LLM recap tests (Phase 9).

## From M1 (2026-12-14, phase 1 closed in an interactive session; the loop is retired, see `prompts.md`)
- [ ] Look at a book on the laptop: `cd app && flutter run -d windows`, tap **Engine probe (dev)**, tap each fixture.
- [ ] Same on the S25+ (USB debugging): `cd app && flutter run -d <device-id>`. When it shows page 1 of the EPUB and
      the PDF, flip `F-ENG-05` `passes` to true (its only unverified step) and commit.
- [ ] Decide proposals 108 and 110 (stale wording in FINAL docs: `docs/modules/libreader.md` "Text", DESIGN §7.3 and
      §8.3 rule 1, the `page_height_pt` comment in `libreader.h`). The session was not allowed to edit FINAL docs.
      Approve them in the Phase 2 or 3 chat and the agent applies them.
- [ ] Decide TXT support before Phase 3 persists anchors: the chapter-text reference layout costs 8.6–12.7 s per
      `.txt` chapter (ADR 0009). Either change the reference layout or drop TXT (DESIGN §3 says "to verify").
- [ ] Reopen if you disagree: proposal 109 was applied by the session (`BookDocument.outline({required String bookId})`
      in the FINAL `docs/modules/reader_ffi.md`), as its recommended option.
- [ ] Push `main` when you're happy with it.
