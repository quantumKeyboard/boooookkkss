# Prompts for building boooookkkss

One phase per chat, in interactive Claude Code (ADR 0010). For each phase:

1. Open a fresh terminal in the repo root, run `claude`, and set the model the phase names (`/model opus` or
   `/model sonnet`).
2. Copy that phase's prompt (the block under its heading) and paste it as the first message.
3. Stay with it: the chat asks you about interfaces, product decisions and owner-only items, and ends the phase by
   giving you a checklist to try by hand.
4. If the chat gets long before the phase is done, it stops at a ticket boundary and tells you. Open a new chat and
   paste **Continue a phase** (bottom of this file).

Project reviews happen twice: at **M5** (core reading app) and **M10** (finished app), using the `evaluator`
subagent. Every other phase closes with the gate and your own check, with no review report.

The repo is the memory: `harness/tickets/`, `harness/features.json`, `harness/PROGRESS.md`, git history.

---

## Phase 2 · Design system · `/model sonnet`

```text
We are starting Phase 2 (Design system, milestone M2) of boooookkkss. Work with me interactively in this chat.

First read prompts.md: "How every phase chat runs", "Per-ticket routine" and "Closing a phase". Follow them.

Phase 2 scope (DESIGN §5, §6, §14): tokens, fonts, gradients, reader themes as data + user CSS, core components with
goldens, the adaptive app shell, the app icon and splash. Features: F-DS-01..F-DS-05.
Specs: docs/modules/design_system.md is already FINAL; tickets 201–207 and 299 already exist. No spec kickoff.

Phase-specific:
1. Before ticket 201: there are no mockups and there will be none (my decision). Rewrite ticket 201 so it writes
   docs/design/VISUAL_SPEC.md from DESIGN §6, docs/design/INSPIRATIONS.md and the logo in app/assets/brand/
   (per screen: spacing, sizes, type roles, colours by token name). Change app/CLAUDE.md's "golden tests compared
   with docs/design/mockups/" to "approved golden images, checked against docs/design/VISUAL_SPEC.md". Show me
   VISUAL_SPEC.md before the component tickets use it.
2. F-DS-04's last step says "matches the approved mockups": I will confirm it against VISUAL_SPEC.md at M2.
3. app/lib/dev/engine_probe.dart has the only raw colour in app/ (probePaperRgba). T203's reader themes supply the
   paper colour; switch the probe to it.
4. Write this rule into design_system's reader-theme docs: theme/user CSS must never change WHAT is drawn (no
   display:none, generated content or text-transform); libreader's page text fails if it does (T108).
5. In app/ import package:material_ui, not package:flutter/material.dart (the old import fails analyze).
6. Any new package (fonts, Riverpod, etc.): use the dependency-vetting skill and ask me before adding it.
```

## Phase 3 · Reader · `/model sonnet` (switch to opus for tile/scroll performance work)

```text
We are starting Phase 3 (Reader, milestone M3: I read a real book for 30 minutes) of boooookkkss. Work with me
interactively in this chat.

First read prompts.md: "How every phase chat runs", "Per-ticket routine" and "Closing a phase". Follow them.

Phase 3 scope (DESIGN §4.1, §6.4–6.5, §7.3, §8, §14): reader screen with tiles, continuous scroll and paged mode, the reader
sheet (typography + themes), TOC, search, go-to, position saved as an anchor, dark themes that keep PDF images.
Features: F-RDR-01..F-RDR-06. Budgets: DESIGN §12 (scroll, open-to-first-page, tile cache cap).
Specs to finalise at kickoff (DRAFT): docs/modules/data.md, docs/modules/reader.md (+ domain types they need).
No tickets exist yet: write 301..398 and the milestone 399.

Phase-specific:
1. Ask me first, before anchors are persisted: TXT books. The chapter-text reference layout is a 100000 pt tall
   page, and a .txt book takes 8.6–12.7 s per lr_chapter_length (ADR 0009). Options: change the reference layout
   (changes offsets; must happen now or never), or drop TXT (DESIGN §3 lists it "to verify").
2. Layout is decided by ADR 0009: pagination at the viewport size + a per-chapter page-offset table (first offset,
   content top, content bottom per page) cached in layout_cache by signature. Continuous scroll stacks pages
   cropped to their content. Add a test that cropped page heights add up to the content height (unmeasured so far).
3. BookDocument.outline({required String bookId}) needs books.id. Until Phase 4's library exists, decide with me what
   id the reader uses for a book opened by path.
4. Outline cost: each entry re-extracts its chapter (a one-chapter book with N TOC entries = N full extractions;
   Pride and Prejudice ~2 s in Debug). Group entries by (chapter, page) in libreader if the TOC screen is slow.
5. pride-and-prejudice.epub lays out with a blank page 0; cover() already skips it.
6. Android is still only proven for page 1 (T107). The reader's integration test must also run on the emulator and
   cover page text and search there (fonts, reopen-by-path).
7. When the reader works, delete the dev probe: app/lib/dev/, its route and home button in app/lib/main.dart,
   app/assets/dev_fixtures/ (+ pubspec entry), app/test/dev/, app/integration_test/engine_probe_test.dart.
8. Measure open-to-first-page and first-tile time on the emulator as well as the desktop (ADR 0009's numbers are
   desktop Release only).
```

## Phase 4 · Library · `/model sonnet`

```text
We are starting Phase 4 (Library, milestone M4: my real folders appear as shelves) of boooookkkss. Work with me
interactively in this chat.

First read prompts.md: "How every phase chat runs", "Per-ticket routine" and "Closing a phase". Follow them.

Phase 4 scope (DESIGN §4.2–4.3, §5, §7.2, §8.3, §11, §14): watched folders become shelves, the indexer (partial hash, metadata,
cover, dominant colour), library grid with sections, the pull-out interaction, book detail, collections and tags.
Features: F-LIB-01..F-LIB-06. Budget: 1,000 books indexed in < 60 s on desktop (DESIGN §12).
Specs to finalise at kickoff (DRAFT): docs/modules/indexer.md, docs/modules/library.md (+ data/domain additions).
No tickets exist yet: write 401..498 and the milestone 499.

Phase-specific:
1. Book identity: books.id is a UUIDv7 assigned at import; the partial hash is sha256(size ‖ first 64 KB ‖ last 64 KB)
   (DESIGN §8.3). Moving a file between folders must keep its identity. Replace whatever temporary id Phase 3 used.
2. Android: folders come from a persisted SAF tree grant, but books must be OPENED from a stable app-private copy,
   never a SAF fd or temporary path. libreader reopens reflowable books by path for chapter text (T108); a vanished
   path makes every pageText fail with LR_E_INTERNAL.
3. Indexing runs in background isolates; covers via BookDocument.cover() (it already skips blank first pages).
4. Test the indexer budget with a generated 1,000-file library (do not commit it; generate it in the test).
```

## Phase 5 · Annotations + project review #1 · `/model opus`

```text
We are starting Phase 5 (Annotations, milestone M5: highlights survive font changes) of boooookkkss. Work with me
interactively in this chat. M5 is project review #1 (evaluator), covering phases 2–5.

First read prompts.md: "How every phase chat runs", "Per-ticket routine" and "Closing a phase". Follow them.

Phase 5 scope (DESIGN §4.4, §8, §14, ADR 0004): highlights and notes, anchors that survive relayout, bookmarks, Markdown
export with auto-sync. Features: F-ANN-01..F-ANN-04.
Specs to finalise at kickoff (DRAFT): docs/modules/annotations.md (+ data/domain additions).
No tickets exist yet: write 501..598 and the milestone 599.

Phase-specific:
1. Anchors are (bookId, chapter, UTF-16 offset in chapter text). Chapter text is defined in docs/modules/libreader.md
   ("Text"). ADR 0004's quote/prefix/suffix is the re-anchoring fallback; test re-anchoring at several font sizes,
   margins and themes on EPUB, PDF and a one-chapter book.
2. The chapter-text cache is count-capped (4 chapters), not MB-capped, and the first pageText of a chapter per layout
   extracts the whole chapter under the doc mutex. Measure on a one-chapter book and decide an MB cap with me.
3. If the outline grouping from Phase 3 (note 4) was not done, do it in this phase.
4. U+200B counts as whitespace and becomes ' ' in chapter text; make sure exports don't show stray spaces in CJK/Thai.
5. Closing: after the gate, run the evaluator subagent (it writes harness/reviews/M5.md). Turn every defect it
   reports into a ticket (5xx, blocking 599), fix them in this chat or the next, then give me the owner checklist.
```

## Phase 6 · Vocabulary · `/model sonnet`

```text
We are starting Phase 6 (Vocabulary, milestone M6) of boooookkkss. Work with me interactively in this chat.

First read prompts.md: "How every phase chat runs", "Per-ticket routine" and "Closing a phase". Follow them.

Phase 6 scope (DESIGN §4.5, §14): offline dictionary + thesaurus from WordNet, the lookup popup with save-to-vault, dotted
underlines for saved words, the Vocabulary Vault and Obsidian export. Features: F-VOC-01..F-VOC-04.
Specs to finalise at kickoff (DRAFT): docs/modules/dictionary.md (+ data/domain additions).
No tickets exist yet: write 601..698 and the milestone 699.

Phase-specific:
1. WordNet → a prebuilt SQLite database (tool/build_wordnet_db.dart). Ship WordNet's licence file with it. Ask me
   before committing a large binary; prefer building it in a script.
2. Underlines are anchored ranges (same anchors as annotations) and use the teal accent, the only teal in the reader
   (app/CLAUDE.md).
3. Lookups never block the UI isolate (SQLite queries off the UI isolate).
4. My request at M5: an app-wide Notes view over one notes folder (picked once, with subfolders, where all notes are
   saved). Read harness/proposals/600-notes-tab.md and settle its open decisions with me at the kickoff, before the
   tickets are written (Vault section vs. its own tab; app notes only or also Markdown files from the folder; subfolder
   layout; migration of the flat export files). I add the features.json entry.
```

## Phase 7 · Stats · `/model sonnet`

```text
We are starting Phase 7 (Stats, milestone M7) of boooookkkss. Work with me interactively in this chat.

First read prompts.md: "How every phase chat runs", "Per-ticket routine" and "Closing a phase". Follow them.

Phase 7 scope (DESIGN §4.6, §6.6, §14): reading session tracking, time remaining, the stats page. Features: F-STA-01..F-STA-03.
Specs to finalise at kickoff (DRAFT): docs/modules/stats.md (+ data/domain additions).
No tickets exist yet: write 701..798 and the milestone 799.

Phase-specific:
1. Sessions start when the reader is in the foreground, pause after 2 min without input, end on leaving
   (docs/modules/stats.md). Test with a fake clock, not real waiting.
2. Time remaining comes from chapter-text length and the reader's measured pace; keep it layout-independent.
3. Stats data must merge cleanly in Phase 8 sync: design rows as per-device, append-only where possible.
```

## Phase 8 · Sync · `/model opus`

```text
We are starting Phase 8 (Sync, milestone M8: laptop ↔ phone round trip) of boooookkkss. Work with me interactively
in this chat.

First read prompts.md: "How every phase chat runs", "Per-ticket routine" and "Closing a phase". Follow them.

Phase 8 scope (DESIGN §4.8, §9, §14, ADR 0013): a drive-synced folder instead of R2. Synced folder setting and test,
per-device op logs with conflict-free merge, books in the shared `books/` folder, remove-from-library that syncs,
progress handoff. Features: F-SYN-01..F-SYN-05 (reworded by ADR 0013).
Budget: sync no-op ≤ 1 directory listing per other device and no file reads (DESIGN §12).
Specs to finalise at kickoff (DRAFT): docs/modules/sync.md (+ data/domain additions).
No tickets exist yet: write 801..898 and the milestone 899.

Phase-specific:
1. No credentials exist: the folder is a plain directory. Tests use temp directories and a drive simulator (late,
   partial and out-of-order files, conflict-copy names), never my Drive.
2. Merge rules (HLC, per-device op logs) are the risky part: property-test them (random op orders converge). Ops name
   books by partial hash.
3. Synced anchors assume the same MuPDF build and fonts on every device (reference lines over ~16k characters wrap
   at a font-dependent point); the quote/prefix/suffix fallback (ADR 0004) must handle a mismatch.
4. The first ticket is an Android spike on my S25+ (ask me before it): read and write small files and list ~1,000 books
   through the Google Drive document provider, copy a large book, behaviour offline. If it is too slow or online-only,
   propose the fallback (a folder-sync app mirroring Drive to a local folder) before building further.
5. Ask me at kickoff: my Drive folder names (`books/library`, `books/poetry`, `laptop/`, `phone/`) and whether the
   Windows app watches `D:\Books` or the Drive copy of `books/` (a book found in both is one book by partial hash). My
   agent in `D:\Books` may organise `books/` and read device folders; it never touches `ops/` (DESIGN §9.6).
6. The M8 round trip needs the laptop and the S25+ through Drive: prepare exact steps for me in the closing checklist.
```

## Phase 9 · Recap · `/model opus`

```text
We are starting Phase 9 (Recap, milestone M9: a real recap on my S25+) of boooookkkss. Work with me interactively
in this chat.

First read prompts.md: "How every phase chat runs", "Per-ticket routine" and "Closing a phase". Follow them.

Phase 9 scope (DESIGN §4.7, §10, §14, ADR 0006): on-device LLM recap engine on the S25+, incremental chunked recap, the
recap UX, recap display on Windows (through the synced folder). Features: F-REC-01..F-REC-04.
Specs to finalise at kickoff (DRAFT): docs/modules/recap.md (+ data/domain additions).
No tickets exist yet: write 901..998 and the milestone 999.

Phase-specific:
1. This phase needs my S25+ (USB debugging). Tell me before the first ticket that needs it; everything else runs on
   the emulator or Windows.
2. Model files are large: never commit them. Ask me where they are downloaded from and check the source and licence
   (dependency-vetting skill).
3. Recap input is chapter text by anchor range; long-running work runs in an Android foreground service and must
   survive the app going to the background.
4. Disk is tight on this laptop (check free space before downloading models or emulator images).
```

## Phase 10 · Polish + project review #2 · `/model sonnet`

```text
We are starting Phase 10 (Polish, milestone M10: daily use) of boooookkkss. Work with me interactively in this chat.
M10 is project review #2 (evaluator), covering phases 6–10, and the end of the plan.

First read prompts.md: "How every phase chat runs", "Per-ticket routine" and "Closing a phase". Follow them.

Phase 10 scope (DESIGN §6.7, §12, §14): motion and transitions, performance budgets met, packaging.
Features: F-POL-01..F-POL-03. No module spec; tickets 1001..1098 and the milestone 1099.

Phase-specific:
1. Check every budget in DESIGN §12 with a test or a recorded measurement (desktop and emulator; S25+ by me).
2. Packaging: Windows installer/zip and an Android release APK or AAB. Build Android release per ABI
   (--target-platform android-arm64,android-x64 or split-per-abi): debug APKs still contain armeabi-v7a
   libflutter.so with no libreader. Ask me about signing keys; never commit them.
3. MuPDF still links tesseract/zxing/barcode libs. Measure the binary size and drop them if nothing uses them
   (that changes native/scripts/build_mupdf_*; rebuild both platforms and rerun all tests).
4. AGPL: the packaged app must offer its source (LICENSE, a source link in About).
5. Closing: after the gate, run the evaluator subagent (it writes harness/reviews/M10.md). Turn every defect into a
   ticket and fix them, then give me the final owner checklist for daily use.
```

---

## How every phase chat runs

1. **Orient.** `cat harness/CURRENT_PHASE`, `tail -80 harness/PROGRESS.md`, `git log --oneline -20`,
   `git status --porcelain -uall`, `harness/reviews/OWNER_TODO.md`, and any file in `harness/proposals/` not marked
   APPLIED. Then `bash scripts/verify.sh`; if it is red on a clean tree, tell me and fix that first.
   - CURRENT_PHASE should be this phase. If it is the previous one, that phase was never closed: tell me, then close it
     ("Closing a phase") with my OK before starting.
   - A dirty tree means an earlier chat stopped mid-ticket: inspect it and the in-progress ticket, then finish it or
     tell me why it should be stashed.
2. **Kickoff** (skip what the prompt says is done).
   - Read DESIGN §14 and the phase's module specs. Finalise the DRAFT specs: tighten the interfaces, write them in
     code as abstract classes/stubs, set **Status: FINAL**, update the table in docs/modules/README.md. Show me the
     interfaces and wait for my OK before freezing them. Ask me only about product decisions DESIGN.md leaves open.
   - Write the phase's tickets in `harness/tickets/` (format in `harness/README.md`): small tracer-bullet tickets,
     each about one focused piece of work, each naming its module spec(s) and the feature ids it advances; the last
     one is the milestone ticket (`type: milestone`, `blocked_by` all the others). Check every feature of the phase
     in `harness/features.json` is covered by a ticket. Show me the list.
   - Commit `Phase <N>: specs finalised + tickets`.
3. **Build.** Work the tickets in order (the lowest number whose `blocked_by` are all done) with the per-ticket
   routine. Tell me in one line which ticket you start, and at the end of each what was verified.
4. **Ask me** (in the chat) when a FINAL contract must change (write `harness/proposals/<ticket>-<slug>.md` first
   and show it to me), when a product decision is needed, when something only I have is needed (a device, an
   account, an asset), or when a ticket is still failing after three serious attempts.
5. **Context.** After each ticket, judge whether there is room for the next one. If not: finish the ticket, make sure
   PROGRESS.md says exactly where things stand, and tell me to open a new chat with "Continue a phase".
6. When only the milestone ticket is left, **close the phase**.

## Per-ticket routine

1. Set the ticket `status: in-progress`. Read its "Read first" list, the module spec(s) it names, and only the
   **interfaces** of its dependencies. Use an Explore subagent for broad searches.
2. Build test-first (`tdd` skill): failing test → minimal code → refactor. Use the `diagnosing-bugs` skill when stuck.
   Stay inside the ticket's scope and its "Out of scope" list.
3. Verify: `bash scripts/verify.sh` (plus `--native` if native/ changed) and every command in the ticket's "Verify"
   section. Check platform behaviour on the platform (Windows run, or the emulator for Android).
4. Before committing, re-read your own diff against the ticket's Acceptance and "Out of scope" (no review subagent).
5. Close out:
   - commit the work: `T<NNN>: <ticket title>`;
   - set the ticket `status: done` and tick its tasks; in `harness/features.json` flip `passes` to true **only** for
     features whose every acceptance step is now verified;
   - append to `harness/PROGRESS.md` and commit (`T<NNN>: progress log`):
     ```
     ## <YYYY-MM-DD HH:MM> · T<NNN> <title>
     - Did: <2–4 bullets>
     - Verified: <commands / tests / devices>
     - Decisions: <any, with the reason>
     - Next session should know: <gotchas, half-truths, follow-ups>
     ```
6. A new dependency: use the `dependency-vetting` skill first, ask me, and name it in the PROGRESS entry.

Never: push, rewrite history, delete fixtures or tickets, edit a FINAL contract without my OK, use raw colours/fonts in
`app/` (use `design_system`), or do FFI/file IO on the UI isolate.

## Closing a phase

1. Every non-milestone ticket of the phase is `done` (list any that aren't and stop).
2. **Gate:** `bash scripts/verify.sh --full`; `cd app && flutter build windows`; `cd app && flutter build apk --debug`;
   the app's integration tests on the emulator (start it with
   `"$LOCALAPPDATA/Android/sdk/emulator/emulator.exe" -avd bk_pixel -no-snapshot-save`, then
   `cd app && flutter test integration_test -d emulator-5554`). Note anything slow or flaky.
3. **Review:** only at M5 and M10 (the `evaluator` subagent writes `harness/reviews/M<N>.md`; its defects become
   tickets that block the milestone). At every other milestone there is no review report.
4. **Owner checklist** in the chat: up to 10 concrete things for me to try on the laptop/emulator/phone, each with what
   I should see. Put anything only I can do in `harness/reviews/OWNER_TODO.md`.
5. Wait for me. When I accept: milestone ticket `status: done`, append `M<N> accepted` (with the gate results) to
   PROGRESS.md, write `<N+1>` to `harness/CURRENT_PHASE`, commit `M<N>: accepted`. If I report problems, turn each
   into a ticket (as in "Fix a bug or act on feedback") and fix them first.

---

## Continue a phase (new chat, mid-phase)

```text
Continue the current phase of boooookkkss with me interactively. Read prompts.md: "How every phase chat runs",
"Per-ticket routine", "Closing a phase", and the current phase's prompt (harness/CURRENT_PHASE says which) for its
phase-specific notes. Orient as described there, list this phase's tickets by status, then continue with the next
ticket.
```

## Fix a bug or act on feedback (any time)

```text
In boooookkkss (interactive): <describe the bug or the feedback, with steps to reproduce>.
Orient briefly (cat harness/CURRENT_PHASE, tail -40 harness/PROGRESS.md, git log --oneline -10). If this is more than
a quick fix, first create a ticket in harness/tickets/ for the current phase (next free number, type: feedback or
feature, and make the milestone ticket blocked_by it). Use the diagnosing-bugs skill for anything not obvious, fix it
test-first, then follow the per-ticket routine in prompts.md.
```

---

## Useful commands
| What | Command |
|---|---|
| Where are we? | `/status` |
| Fast checks / only changed packages | `bash scripts/verify.sh` / `bash scripts/verify.sh --changed` |
| Native C tests | `bash scripts/verify.sh --native` |
| Everything + fixtures + Windows integration | `bash scripts/verify.sh --full` |
| Run the app | `cd app && flutter run -d windows` / `-d emulator-5554` / `-d <phone id>` |
| Start the emulator | `"$LOCALAPPDATA/Android/sdk/emulator/emulator.exe" -avd bk_pixel -no-snapshot-save` |
| Rebuild MuPDF for Android | `bash native/scripts/build_mupdf_android.sh [--clean] [arm64-v8a x86_64]` |
| Test the hooks | `bash tool/harness_selftest.sh` |
