# Prompts for building boooookkkss, one phase per chat

From Phase 2 on, the project is built in ordinary interactive Claude Code sessions, not by `harness/loop.sh`.
**One phase per chat.** If a phase is too big for one chat, stop at a ticket boundary and continue in a new chat
(prompt B). The repo stays the memory: tickets, `harness/features.json`, `harness/PROGRESS.md`, git history.

## How to use this file
1. Open a fresh terminal in the repo root and run `claude`. Pick the model for the phase (table at the end): `/model opus` or `/model sonnet`.
2. Paste the prompt below that fits, with `<N>` replaced by the phase number.
3. Answer the questions it asks. It stops for your decisions on contracts, product questions and the milestone.
4. When the context gets heavy (roughly 3–4 tickets in, or after a long debugging session), the session should
   stop at a ticket boundary and hand off. Start a new chat with prompt B.

What stays the same (enforced by `.claude/` hooks and CLAUDE.md, whatever the prompt says):
- `scripts/verify.sh` is the single check. The Stop hook runs `verify.sh --changed` when Dart/C/YAML changed.
- The git guard blocks push, hard reset, clean, rebase, amend and recursive deletes of protected paths. **You push.**
- `features.json`: only `passes` may change (checked by `verify.sh`), and only when every acceptance step is verified.
- FINAL contracts (`libreader.h`, FINAL module specs, `docs/DESIGN.md`, ADRs) change only with your OK.

---

## A. Start a phase (paste at the start of a fresh chat)

```text
We are starting Phase <N> of boooookkkss, working interactively (no loop). Read prompts.md, section
"Phase notes" for Phase <N>, and follow this:

1. Orient: `cat harness/CURRENT_PHASE`, `tail -80 harness/PROGRESS.md`, `git log --oneline -20`, `git status`,
   harness/reviews/OWNER_TODO.md, files in harness/proposals/ not marked APPLIED, and the previous milestone's review.
   If CURRENT_PHASE is still <N-1>, close that phase first (section D of prompts.md), with my OK.
   Run `bash scripts/verify.sh` and report if it is red on a clean tree before doing anything else.
2. Kickoff (skip any step that is already done):
   - Read docs/DESIGN.md §14 and the module specs for this phase (docs/modules/README.md lists them).
     Finalise DRAFT specs: tighten the interfaces, write them in code as abstract classes/stubs, set status FINAL.
     Show me the interface changes and ask before you freeze them; ask me only about product decisions not
     already settled in DESIGN.md.
   - If harness/tickets/ has no tickets for phase <N>, break the phase into tracer-bullet tickets in the existing
     frontmatter format, numbered <N>01..<N>98, each about one focused session of work, each naming its module
     spec(s) and the feature ids it advances; the milestone ticket is <N>99 (type: milestone, blocked_by all).
     Check every phase-<N> feature in harness/features.json is covered by a ticket.
   - Commit `Phase <N>: specs finalised + tickets`.
3. Then work the tickets in order (lowest number whose blocked_by are all done), one at a time, with the
   per-ticket routine in prompts.md section "Per-ticket routine". Tell me in one line which ticket you are
   starting and, at the end of each, what was verified.
4. Stop and ask me when: a FINAL contract must change (write harness/proposals/<ticket>-<slug>.md first and show
   me), a product decision is needed, a device/account/asset only I have is needed, or a ticket fails review 3 times.
5. Context: after each ticket, judge whether there is room for the next. If not, finish the ticket, make sure
   PROGRESS.md says exactly where things stand, and tell me to open a new chat with prompt B.
6. When only the milestone ticket is left, do section D (close the phase) and give me the owner checklist.
```

## B. Continue a phase in a new chat

```text
Continue Phase <N> of boooookkkss interactively (no loop). Read prompts.md (the "Per-ticket routine" and the
Phase <N> notes). Orient: `cat harness/CURRENT_PHASE`, `tail -80 harness/PROGRESS.md`, `git log --oneline -20`,
`git status --porcelain -uall`. If the tree is dirty, a previous chat stopped mid-ticket: inspect the changes
and the ticket marked in-progress, then either finish it or tell me why it should be stashed.
List this phase's tickets by status, then continue with the next ticket using the per-ticket routine.
Same stopping rules as before: ask me about contract changes, product decisions and owner-only items; hand off to a
new chat when the context gets heavy; close the phase (prompts.md section D) when only the milestone ticket is left.
```

## C. Fix a bug or act on my feedback (any time)

```text
In boooookkkss (interactive, no loop): <describe the bug or feedback, with steps to reproduce>.
Orient briefly (`cat harness/CURRENT_PHASE`, `tail -40 harness/PROGRESS.md`, `git log --oneline -10`).
If this is more than a quick fix, create a ticket in harness/tickets/ for the current phase (next free number,
type: feedback or feature, the milestone ticket blocked_by it) before starting. Use the diagnosing-bugs skill for
anything not obvious, fix it test-first, then follow the per-ticket routine in prompts.md.
```

## D. Close a phase (milestone)

Usually the end of prompt A/B. To do it on its own in a fresh chat:

```text
Close Phase <N> of boooookkkss (milestone M<N>), interactively. Read prompts.md section D and do it.
```

What "close the phase" means:
1. Every non-milestone ticket of the phase is `done` (list any that aren't and stop).
2. Gate: `bash scripts/verify.sh --full`; `cd app && flutter build windows`; `cd app && flutter build apk --debug`;
   the app's integration tests on the Android emulator (`emulator -avd bk_pixel`, then
   `cd app && flutter test integration_test -d emulator-5554`). Note durations and anything flaky.
3. Review depth: M5, M8 and M10 get the full `evaluator` subagent (`/milestone-review`). The other milestones get a
   light review: write `harness/reviews/M<N>.md` yourself, with the gate results, features of the phase and their
   `passes`, known gaps, and an **Owner checklist** (what I should try by hand, ≤10 items, each a concrete action
   with what I should see).
4. Add owner-only items to `harness/reviews/OWNER_TODO.md`.
5. Show me the checklist and wait. When I accept: set the milestone ticket `status: done`, append
   "M<N> accepted" to PROGRESS.md, write `<N+1>` to harness/CURRENT_PHASE, commit `M<N>: accepted`.
   If I report problems: turn them into tickets (prompt C) and loop.

---

## Per-ticket routine (every ticket, every phase)

1. Set the ticket `status: in-progress`. Read its "Read first" list, the module spec(s) it names, and only the
   **interfaces** of dependencies. Use an Explore subagent for broad searches.
2. Build test-first (`tdd` skill): failing test → minimal code → refactor. `diagnosing-bugs` skill when stuck.
   Stay inside the ticket's scope and its "Out of scope" list.
3. Verify: `bash scripts/verify.sh` (plus `--native` if native/ changed) and every command in the ticket's "Verify"
   section. Platform behaviour is checked on the platform (Windows run, or emulator for Android).
4. Review: run the `reviewer` subagent on the ticket. Fix every MUST-FIX, re-verify, re-review (max 3 rounds).
5. Close out, in this order:
   - commit the work: `T<NNN>: <ticket title>`;
   - ticket `status: done`, tasks ticked; in `harness/features.json` flip `passes` to true **only** for features
     whose every acceptance step is now verified;
   - append to `harness/PROGRESS.md`, then commit (`T<NNN>: progress log`):
     ```
     ## <YYYY-MM-DD HH:MM> · T<NNN> <title>
     - Did: <2–4 bullets>
     - Verified: <commands / tests / devices>
     - Decisions: <any, with the reason>
     - Next session should know: <gotchas, half-truths, follow-ups>
     ```
6. New dependency? Use the `dependency-vetting` skill first and name it in the PROGRESS entry.

Never: push, rewrite history, delete fixtures or tickets, edit a FINAL contract without my OK, use raw
colours/fonts in `app/` (use `design_system`), or do FFI/file IO on the UI isolate.

---

## Phase notes

Carry these into the phase's chat. They come from PROGRESS.md "Next session should know" entries and the M0/M1
reviews. Strike items out here when they are done.

### Phase 2 — Design system (M2: gallery + shell look right) · model: sonnet
- Tickets 201–207 and 299 already exist, and `design_system.md` is already FINAL, so the kickoff is mostly done.
- **Rewrite ticket 201 first.** There are no mockups and there will be none (owner decision, 2026-12-13). 201 must build
  `docs/design/VISUAL_SPEC.md` from DESIGN §6, `docs/design/INSPIRATIONS.md` and the logo in `app/assets/brand/`
  instead of blocking on `docs/design/mockups/`. Goldens are then compared with approved golden images, not mockups;
  `app/CLAUDE.md` and ticket 299 say "mockups": ask me to confirm the wording change before editing them.
- `probePaperRgba = 0xFFFFFFFF` in `app/lib/dev/engine_probe.dart` is the one raw colour in app/; T203's reader themes
  should supply the paper colour.
- Reader theme CSS must never change *what* is drawn (no `display:none`, generated content, `text-transform`), or
  page text fails loudly (T108). Write this rule into design_system's theme docs.
- Use `package:material_ui` instead of `package:flutter/material.dart` in app/ (deprecated import fails analyze).

### Phase 3 — Reader (M3: read a real book for 30 min) · model: sonnet (opus for tile/scroll performance)
- Kickoff finalises `data.md` and `reader.md` (DRAFT).
- Continuous scroll is decided by **ADR 0009**: pagination at the viewport size + a per-chapter page-offset table
  (first offset, content top, content bottom per page) in `layout_cache`; continuous mode stacks pages cropped to content.
  Check that cropped page heights add up to the tall content height (the "gap ≤ one line" claim is unmeasured).
- **Decide before anchors are persisted:** TXT books. The chapter-text reference layout is a 100000 pt tall page; for a
  `.txt` book `lr_chapter_length` takes 8.6–12.7 s. Options: change the reference layout (changes offsets), or drop TXT
  (DESIGN §3 lists it "to verify"). Ask me.
- Pending owner decision: proposals 108 and 110 (stale wording in `libreader.md`, DESIGN §7.3 / §8.3 rule 1,
  `libreader.h`'s `page_height_pt` comment). Ask me to approve before the reader relies on those texts.
- Delete the dev probe when the reader lands: `app/lib/dev/`, its route and home button in `app/lib/main.dart`,
  `app/assets/dev_fixtures/` (+ the pubspec entry), `app/test/dev/`, `app/integration_test/engine_probe_test.dart`
  (replace it with a reader integration test that also runs on the emulator).
- Pride-and-prejudice.epub lays out with a blank page 0 (cover is page 1); `cover()` already skips blank pages.
- `outline()` now takes `bookId` (proposal 109). Outline cost: each entry re-extracts its chapter; a one-chapter book
  with N TOC entries is N whole-book extractions (P&P ~2 s Debug). Group entries by (chapter, page) before M5.
- Re-measure layout/first-tile numbers on a phone-class device before M3 (ADR 0009 numbers are desktop Release).

### Phase 4 — Library (M4: real folders appear as shelves) · model: sonnet
- Kickoff finalises `indexer.md` and `library.md`.
- Android: books must be opened from a stable app-private copy, never a SAF fd/temporary path. libreader reopens
  reflowable books by path for chapter text (T108), so a vanished path → every `pageText` fails with LR_E_INTERNAL.
- Partial hash identity: `sha256(size ‖ first 64 KB ‖ last 64 KB)` (DESIGN §8.3). `books.id` is a UUIDv7 assigned at
  import and is what `outline(bookId:)` and every `Anchor` carry.

### Phase 5 — Annotations (M5: highlights survive font changes) · model: opus · full evaluator review
- Kickoff finalises `annotations.md`. ADR 0004 (quote/prefix/suffix) is the re-anchoring fallback.
- Chapter-text cache is count-capped (4), not MB-capped; first `pageText` of a chapter per layout extracts the whole
  chapter under the doc mutex. Measure on one-chapter books; decide the MB cap.
- U+200B counts as whitespace → `' '` in chapter text (stable, but adds spaces in CJK/Thai exports).
- The outline grouping item from Phase 3 must be done by M5.

### Phase 6 — Vocabulary (M6) · model: sonnet
- Kickoff finalises `dictionary.md` (WordNet → prebuilt SQLite; check the licence file is shipped).

### Phase 7 — Stats (M7) · model: sonnet
- Kickoff finalises `stats.md`.

### Phase 8 — Sync (M8: laptop ↔ phone round trip) · model: opus · full evaluator review
- Kickoff finalises `sync.md`. R2 credentials come from me: git-ignored `.env.local` / secure storage. Never commit them.
- Synced anchors assume the same MuPDF build and fonts on every device (reference lines > ~16k chars wrap at a
  font-dependent point); ADR 0004's quote/prefix/suffix is the fallback.

### Phase 9 — Recap (M9: real recap on the S25+) · model: opus
- Kickoff finalises `recap.md`. The S25+ (USB debugging) is needed here; everything earlier runs on the emulator.

### Phase 10 — Polish (M10: daily use) · model: sonnet · full evaluator review
- Debug APKs still contain `armeabi-v7a/libflutter.so` without libreader: build release with
  `--target-platform android-arm64,android-x64` (or split per ABI) so no 32-bit APK without the engine ships.
- tesseract/zxing/barcode libs are still linked into MuPDF; measure binary size and drop them if unused.

---

## Models per phase
From `harness/models.conf`: phases 1, 5, 8, 9 → **opus**; 2, 3, 4, 6, 7, 10 → **sonnet** (opus for hard
performance or concurrency work). Switch with `/model` at the start of the chat.

## Useful commands
| What | Command |
|---|---|
| Where are we? | `/status` |
| Fast checks / only changed packages | `bash scripts/verify.sh` / `bash scripts/verify.sh --changed` |
| Native C tests | `bash scripts/verify.sh --native` |
| Everything + Windows integration + fixtures | `bash scripts/verify.sh --full` |
| Run the app | `cd app && flutter run -d windows` / `-d emulator-5554` |
| Start the emulator | `"$LOCALAPPDATA/Android/sdk/emulator/emulator.exe" -avd bk_pixel -no-snapshot-save` |
| Rebuild MuPDF for Android | `bash native/scripts/build_mupdf_android.sh [--clean] [arm64-v8a x86_64]` |
| Full milestone evaluation | `/milestone-review` (M5, M8, M10) |
