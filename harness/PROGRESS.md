# Progress log

Append-only. Newest at the bottom. One entry per session (format in `harness/prompts/worker.md`).

## 2026-12-12 · Planning (claude.ai)
- Did: settled product, architecture, design, sync, recap and build system; produced this starter kit.
- Next session should know: start with `harness/prompts/initializer.md` interactively, then `bash harness/loop.sh`.

## 2026-12-12 · Initializer: environment OK, harness validated
- Did: checked toolchain; first commit `chore: starter kit` (empty `master` renamed to `main`); configured supermatt skills
  (`docs/agents/*`: tickets in `harness/tickets/`, glossary `docs/CONTEXT.md`, ADRs `docs/adr/`, default triage labels,
  peers `auto`) + `## Agent skills` in CLAUDE.md; added `.gitattributes` (LF everywhere — global `core.autocrlf=true` would otherwise
  CRLF the `.sh` files).
- Verified: Flutter 3.50.3 / Dart 3.14.3 stable, git 2.54, jq 1.8.2, cmake 4.4.4, bash 5.3; VS Build Tools 2022 + Win SDK 10.0.26100;
  Android SDK 37 with NDK 27.1.12297006 and 28.2.13676358, SDK cmake 3.22.1. `jq empty harness/features.json` (52 features);
  `bash -n` on all hooks/scripts/loop.sh; git-guard blocks `git push`; PostToolUse hook reported an analyzer error on a scratch
  `.dart` file and passed silently once fixed (file deleted); `verify.sh --changed` green on empty workspace.
- Decisions: Matt Pocock skills come from the `supermatt` plugin (synced from claude.ai), so the setup skill is
  `setup-supermatt-skills`; `to-tickets` and the setup skill are user-invoked only (`disable-model-invocation`).
- Next session should know: Android toolchain is not ready yet: `cmdline-tools` missing, licenses unaccepted, and `java` on PATH
  is 1.8 (a JBR 17 exists at `~/.jdks/jbr-17.0.14`). Matters for ticket 004 / Phase 1 Android, not for Windows work.
  `ninja` is not on PATH (VS ships one under BuildTools/Common7/IDE/CommonExtensions/Microsoft/CMake/Ninja); `clang-format`
  not installed, so the post-edit hook skips C formatting.

## 2026-12-12 · Initializer follow-up: Android toolchain ready
- Did: installed cmdline-tools 24.0 at `$ANDROID_HOME/cmdline-tools/latest`; set user env `ANDROID_HOME`, `ANDROID_SDK_ROOT`,
  `JAVA_HOME` (JBR 17.0.14) and Path entries for JDK bin, cmdline-tools and platform-tools; `flutter config --jdk-dir` → JBR 17;
  allowed submodule pinning, `git ls-remote`, and `bash|python tool/…` in `.claude/settings.json`.
- Verified: `flutter doctor -v` Android toolchain [√], all licenses accepted.
- Next session should know: supersedes the Android warning above. Several `adb.exe` copies exist on PATH (SDK, chocolatey, scrcpy);
  use the SDK one if device detection misbehaves. `ANDROID_NDK_HOME` is deliberately unset (NDK 27.1 and 28.2 installed).

## 2026-12-12 · T001 Scaffold the Dart pub workspace, app and package skeletons (BLOCKED on LICENSE)
- Did: root pub workspace (`pubspec.yaml`) + shared strict `analysis_options.yaml`; `flutter create` app (windows, android) reduced to a
  placeholder `BoooookkkssApp` + smoke test; skeletons with placeholder tests for domain, design_system (Flutter), data, indexer,
  dictionary, sync, recap; README workspace/licence section.
- Verified: `bash scripts/verify.sh` OK (analyze + tests for all 8 packages); `cd app && flutter build windows --debug` OK.
- Decisions: `app/pubspec.lock` removed (workspace lock lives at root `pubspec.lock`). Dependencies added: `lints` and `test` (dart.dev
  packages) and `material_ui` (from the Flutter 3.50 `flutter create` template, hosted on pub.dev) — no further vetting done.
- Next session should know: `LICENSE` (AGPL-3.0 verbatim) is NOT added — no network in the worker session. Owner runs
  `curl -fsSL https://www.gnu.org/licenses/agpl-3.0.txt -o LICENSE`, sets ticket 001 to `status: todo`; then confirm, run verify,
  set `done` and flip `F-SET-01` (not flipped yet). Worker sessions cannot run ad-hoc scripts or network commands without approval.

## 2026-12-12 · T001 close-out (LICENSE confirmed)
- Did: confirmed owner-added `LICENSE` (AGPL-3.0, 661 lines); ticked the task; re-ran verify and the Windows debug build; ticket `done`, `F-SET-01` flipped to passes.
- Verified: `bash scripts/verify.sh` OK; `cd app && flutter build windows --debug` OK; `app/windows` and `app/android` exist.
- Decisions: reviewer flagged `material_ui` as unvetted. Tried `package:flutter/material.dart` instead: the SDK analyzer reports it
  deprecated ("Use package:material_ui/material_ui.dart instead", deprecated after v3.47), so verify fails; reverted to `material_ui`.
  Vetting evidence: the Flutter 3.50 SDK itself names it as the replacement and `flutter create` emits it. NOT verified: pub.dev publisher
  and repo link (no network permission in this session).
- Next session should know: owner should glance at https://pub.dev/packages/material_ui to confirm the verified publisher is flutter.dev.
  Reviewer's formal verdict was FIX on that item only (it could not run commands). Root `pubspec.lock` labels `material_ui` as
  `transitive` although `app/pubspec.yaml` lists it directly; `pub get` regenerates it unchanged (workspace lock quirk).

## 2026-12-12 · T002 Build the fixtures corpus (BLOCKED: no network / script execution)
- Did: wrote `tool/make_fixtures.py` (stdlib-only generators for text PDF with outline, image-only PDF, RC4 password PDF, CBZ, FB2;
  `corrupt` and `check` subcommands), `tool/fetch_fixtures.sh` (3 Gutenberg downloads), `fixtures/expected.json`, `fixtures/SOURCES.md`;
  `.gitattributes` now marks `fixtures/**` binary so PDF xref offsets/truncated archives are never normalised.
- Verified: only `jq empty`-level reasoning; **nothing was executed**. `curl -fL -o fixtures/…` and `python tool/…` both prompted for
  approval despite the allow rules in `.claude/settings.json`, and the session cannot answer prompts. Scripts were reviewed by eye only.
- Decisions: did not wrap downloads in a script to bypass the prompt (that would circumvent the permission gate). FB2 is generated
  (Gutenberg doesn't reliably serve it). Long novel = Pride and Prejudice (1342); short rich-TOC book + MOBI = Alice (11).
- Next session should know: ticket 002 is `blocked` with a `## Needs owner` section (run 4 commands, then set `todo`). F-SET-03 not
  flipped. The allow-list rules for `curl`/`python tool/` apparently don't take effect in worker sessions — T003/T004 (git submodule,
  cmake) may hit the same issue; consider fixing permissions (e.g. `.claude/settings.local.json` or permission mode) before the next loop.
  Tickets 003 and 005 do not depend on 002 and are the next picks if the loop continues past a blocked ticket.

## 2026-12-12 23:30 · T003 Pin MuPDF as a submodule and build static libs for Windows x64
- Did: `third_party/mupdf` submodule pinned to tag 1.28.7 (`7f219ad86…`) with nested submodules; ADR 0002 "Pinned version" section;
  `native/scripts/build_mupdf_windows.ps1` + `mupdf_win_overrides.targets` build the official `platform/win32/mupdf.sln` library
  projects (Release + Debug, x64) into git-ignored `native/prebuilt/windows-x64/{Release,Debug}/` without modifying MuPDF sources.
- Verified: ran the script (both configs, 10 .lib each: libmupdf, libthirdparty, libresources, libharfbuzz, libextract, libleptonica,
  libtesseract, libzxing, libmubarcode, libpkcs7); `bash scripts/verify.sh` and `--native` OK; reviewer PASS.
- Decisions: toolset forced to v143 (project files say v142); per-project IntDir and bin2coff path overridden via
  `ForceImportBeforeCppTargets` (shared IntDir collides, bin2coff path is hard-coded `Release\`); minimal fonts = TOFU_CJK_EXT/EMOJI/HISTORIC
  through the `CL` env var (`-FullFonts` disables). libmupdf.lib is large (~740 MB Release, LTCG objects) — expected, `prebuilt/` is ignored.
- Next session should know: F-SET-04 NOT flipped (Android acceptance step belongs to T004). T102 must link all 10 libs and measure the
  font size impact in the final binary (ADR says so). Reviewer SHOULD-FIX: size numbers for default vs `-FullFonts` not measured yet.
  A full build takes ~5 min. HEAD moved mid-session (owner commit 27df148 unblocking T002) — T002 is now `todo` presumably.

## 2026-12-12 23:30 · T002 Build the fixtures corpus
- Did: ran `tool/fetch_fixtures.sh` (3 Gutenberg downloads), `make_fixtures.py generate|corrupt|check`; all fixtures now committed (< 1 MB each).
  Fixed `expected.json`: the Pride and Prejudice EPUB uses a drop cap ("I T is a truth…"), so the phrase starts at "is a truth".
  `.gitignore` gained `__pycache__/`.
- Verified: `python tool/make_fixtures.py check` → OK; `jq` on expected.json; `bash scripts/verify.sh` OK; reviewer PASS. F-SET-03 flipped.
- Decisions: none beyond the phrase fix.
- Next session should know: reviewer SHOULD-FIX items for later tickets: MOBI phrase and `password.pdf` (RC4-40, user password `fixture`) are only
  proven once native open tests (T102+) run them; `password.pdf` outline strings are unencrypted (harmless unless tested). verify.sh does not
  run `make_fixtures.py check`; no checksums recorded in SOURCES.md. Remaining phase 0: T004 (Android MuPDF), T005, then milestone T009.

## 2026-12-12 23:45 · T004 Build MuPDF static libs for Android (arm64-v8a, x86_64)
- Did: `native/scripts/build_mupdf_android.sh` drives MuPDF's own Makefile (`make libs`) with the NDK clang/llvm-ar (NDK-bundled GNU make on Windows),
  API 26, NDK 28.2.13676358 (auto-detected: `ANDROID_NDK_HOME`, else highest under `$ANDROID_SDK_ROOT/ndk`). Output (git-ignored):
  `native/prebuilt/android/{arm64-v8a,x86_64}/libmupdf.a` (~26 MB) + `libmupdf-third.a` (~14 MB). ADR 0002 "Pinned version" documents it.
- Verified: full `--clean` build of both ABIs (~2 min each); `file` shows aarch64 / x86-64 ELF objects; `bash scripts/verify.sh` and `--native` OK;
  submodule stays clean in `git status`; reviewer PASS. `F-SET-04` flipped (submodule pin T003, Windows T003, Android T004).
- Decisions: Makefile instead of `platform/java/Android.mk` because Android.mk hard-codes TOFU_NOTO/CJK/SIL and compiles only URW fonts (no Noto fallback);
  same minimal-font switches as Windows + `-fPIC`. The script restores tracked `third_party/mupdf/generated/*` on exit (the Makefile regenerates them) and adds
  `/generated/` to the submodule's local `info/exclude` (hyphen source is untracked upstream).
- Next session should know: `pkg-config: command not found` lines during the build are harmless. T107 must link harfbuzz's C++ runtime (c++_shared/c++_static),
  plus `-lm -llog`; 16 KB page-size linker flags are a T107 concern. Remaining phase 0: T005 (harness self-test), then milestone T009.

## 2026-12-12 · T005 Harness self-test
- Did: `tool/harness_selftest.sh` pipes synthetic hook JSON into `git-guard.sh` and `post-edit.sh` (21 cases: settings.json wiring, blocked/allowed git+rm commands,
  analyzer error vs clean .dart in a temp dir, features.json `passes` flip accepted / rename, acceptance edit, removal, invalid JSON rejected in a temp git repo).
  `scripts/verify.sh` runs it (after "harness sanity") when `.claude/`, `harness/` or the script has uncommitted changes, or in `--full`.
- Verified: `bash tool/harness_selftest.sh` → 21 passed; `bash scripts/verify.sh` OK. Reviewer could not run commands (Bash denied) — static verdict had no MUST-FIX;
  SHOULD-FIX items (settings.json wiring assertion, single self-test run in verify.sh) applied. F-SET-02 flipped.
- Decisions: the trigger is "uncommitted changes" so it does not run on a clean tree (keeps the common path fast); no hook policy changed.
- Next session should know: `warning`-level analyzer branch and the `*.c|*.h` branch of post-edit are untested. All phase-0 tickets except milestone T009 are done.

## 2026-12-13 · M0 accepted (supervisor, on owner's delegation)
- Did: evaluator review `harness/reviews/M0.md` READY FOR OWNER; owner delegated supervision of phases 1→10 to the main session
  (reviews only at M5, M8, M10; no mockups; Android checks on an emulator; S25+ only for phase 9 recap). T009 done; CURRENT_PHASE=1.
  M0 defects → tickets 111 (D1, D2: Android script paths + failure path; 107 now blocked_by 111) and 112 (D3, D5, D6: harness hardening).
  D4 (minSdk 26) stays in 107. D7: ticked the task boxes in 002 and 005. User env vars ANDROID_HOME/ANDROID_SDK_ROOT/JAVA_HOME now use
  forward slashes. Owner-only items and the decisions taken on the M0 checklist are in `harness/reviews/OWNER_TODO.md`.
- Next session should know: no mockups will ever be provided. Phase 2 builds `docs/design/VISUAL_SPEC.md` from DESIGN §6 (+ INSPIRATIONS.md
  if the owner sends it). An x86_64 emulator AVD `bk_pixel` is being set up for ticket 107.

## 2026-12-13 00:37 · T101 Domain core value types
- Did: all Phase 1 types from `docs/modules/domain.md` in `packages/domain/lib/src/` (anchor, engine_types, geometry, text_range, hashing),
  exported from `domain.dart`; value `==`/`hashCode`/`toString` everywhere; `PageText` stores unmodifiable copies of its lists.
  Placeholder `domainPackageName` removed; `test/domain_test.dart` is now the purity test (scans `lib/` for dart:io/ffi/ui/flutter/package:ffi
  imports and the pubspec for flutter/ffi deps).
- Verified: `bash scripts/verify.sh` and `--changed` OK (domain: 52 tests, incl. seeded-Random property tests for Anchor ordering and
  signature stability); ~35 hand-applied mutations all red; reviewer FIX → fixed (const factories hid `==`, no head≠tail golden) → PASS.
- Decisions:
  - **Frozen formats** (persisted; do not change): `partialHash` = sha256(8-byte big-endian size ‖ head ‖ tail), head/tail = min(size, 64 KB)
    bytes each (overlap for < 128 KB files), wrong lengths → ArgumentError. `layoutSignature` = sha256("ls1" ‖ u32-BE UTF-8 length + bytes of
    fontFamily ‖ float64-BE fontSize, width, lineSpacing, margins ‖ length-prefixed themeCss); −0.0 normalised, NaN/∞ rejected.
    Goldens were computed independently with `printf … | sha256sum` and pinned in tests.
  - `Anchor.compareTo` = chapter, offset, then bookId as a final tiebreak, so compareTo == 0 ⇔ ==.
  - Public API beyond the spec list (additive only, no proposal needed per reviewer): `partialHashChunkBytes` (64 KB) so callers know how much
    to read; `Rect.width`/`Rect.height`. Rect fields are `left, top, right, bottom` (MuPDF fz_rect order). Spec could list them next revision.
  - Dependency: `crypto: ^3.0.8` (dart-lang, pub.dev) as a direct dep of domain. Vetting: already resolved from pub.dev in the lock as a
    transitive dep of dart-lang's `analyzer`/`web_socket_channel`; `dart pub outdated` shows 3.0.8 is current. Upstream web pages could not be
    opened (WebFetch not permitted in worker sessions).
- Next session should know: worker sessions can't run the tdd skill's `mutate.sh` or `cp -r` / brace-group shell commands (approval needed),
  so mutations were applied by hand with Edit. `partialHash` takes `List<int>` raw bytes; the data module must read head/tail itself.
  Reviewer note for T110: FINAL `layoutSignature` has no page-height input — fine for tall-page layout, matters if paged mode splits by height.

## 2026-12-13 00:40 · Supervisor: Android emulator ready
- Did: installed `system-images/android-36/google_apis/x86_64` (this SDK's sdkmanager wants the slash form); created AVD `bk_pixel`
  (pixel_7, 2 GB RAM, 4 GB data partition, since disk is tight).
- Verified: headless boot `emulator -avd bk_pixel -no-window -no-audio -no-snapshot-save -no-boot-anim` → `emulator-5554`,
  `sys.boot_completed=1` after ~75 s, API 36; then `adb -s emulator-5554 emu kill`.
- Next session should know: for ticket 107 start it with `flutter emulators --launch bk_pixel` (or the headless command above), wait for
  boot, run tests with `-d emulator-5554`, and kill it when done. Free disk is ~20 GB on C:, so don't create more AVDs.

## 2026-12-13 03:59 · T102 libreader: CMake project, open/info/close, errors, C tests
- Did: `native/libreader/` CMake project (shared `libreader.dll`/`.so`, `LR_BUILD_TESTS`, opt-in `LR_ASAN`; links the 10 prebuilt
  MuPDF libs per config on Windows, `libmupdf.a`+`libmupdf-third.a` on Android — Android branch untested until T107).
  `src/`: lr_error (thread-local message), lr_platform (mutex/once), lr_lib (base ctx + FZ_LOCK_MAX locks), lr_doc (open/close/info,
  layout, page↔location, page size). `tests/lr_tests.c`: 18 CTest cases; fixture expectations generated from `fixtures/expected.json`
  at configure time. ADR 0002 format table filled.
- Verified: `bash scripts/verify.sh` OK; `bash scripts/verify.sh --native` 18/18 (fixtures table prints format/chapters/pages/text).
  Hand mutations (≈20) all red, incl. no-op MuPDF locks → parallel_documents hangs; no per-doc lock → shared-doc test crashes.
  Release `libreader.dll` = 20.5 MB (Debug 42 MB) with the minimal-font MuPDF build.
- Decisions:
  - Each `lr_doc` owns an `fz_clone_context` + mutex; every call locks the doc. The base context is refcounted by live clones and dropped
    last: MuPDF (Debug/Memento build) segfaulted when a clone was dropped after its master. `lr_shutdown` with open docs defers the drop;
    those docs keep working. Repeated `lr_init` re-uses the base (new `store_limit_bytes` ignored). `lr_init(NULL, …)` is allowed.
  - Pages are 0-based, global for the current layout. Fixed docs: chapter == page, page_in_chapter 0, chapter_count == page_count.
  - Not initialised → `LR_E_ARG`. Zero pages, HTML/SVG/unknown MuPDF formats → `LR_E_OPEN`. Encrypted → `LR_E_PASSWORD` (no password API).
  - `has_text_layer`: any non-space char in the first 8 pages (stext), cached. Format from `FZ_META_FORMAT` (CBZ reports "zip").
  - Per-document CSS via `fz_style_document(ctx, doc, 1, css)` (the global `fz_set_user_css` is deprecated and shared by clones).
  - MuPDF warnings/errors are silenced (no stderr); messages come back through `lr_last_error`.
- Next session should know:
  - Worker sessions cannot run `ctest` or the test exe directly (approval); go through `verify.sh --native` — output shows only on failure.
  - ASan build compiles and links but was never run (needs the MSVC ASan runtime on PATH + approval).
  - MOBI is ONE MuPDF chapter (Alice: 101 pages) — matters for T108 chapter offsets. Opening a reflowable book lays it out at MuPDF's
    default size, and the first `lr_layout` lays it out again (T105/T108: consider deferring the open-time count).
  - Dart side (T104) must never call `lr_doc_close` concurrently with other calls on that doc. Any failed `lr_layout` leaves page_count 0
    (mapping calls → LR_E_RANGE) until a later layout succeeds (path untested: no fixture makes layout throw).
  - OOM inside MuPDF is thrown as FZ_ERROR_SYSTEM (shared with syscall errors; 1.28.7 has no FZ_ERROR_MEMORY), so it surfaces as the
    call's generic status, not LR_E_OOM. Follow-up if it matters: map FZ_ERROR_SYSTEM "malloc" messages to LR_E_OOM.
  - Debug MuPDF's lock checker tracks at most 100 contexts per process (Debug-only). Review SHOULD-FIX still open: `parallel_documents`
    catches missing MuPDF locks as a hang (CTest timeout), which is timing-dependent — strengthen when T103 adds rendering.
  - Unverified surviving mutations: the whitespace filter in the text probe and the has_text_layer cache (no fixture tells them apart).

## 2026-12-13 08:57 · T103 libreader: worker pool, async tile render, cancellation
- Did: resumed a crashed session's dirty tree (most of T103 written; build broken by an undeclared
  `lr_test_notify_job_started` call — removed). `src/lr_render.c`: FIFO worker pool (one `fz_clone_context` per worker),
  `lr_render_tile_async` / `lr_cancel` / `lr_free_pixels` / `lr_render_cover`, invert_text outside image blocks, compositing
  over `background_rgba`. `src/lr_dart.c`: posting via `Dart_PostCObject_DL`; `LR_TEST_POST` builds route messages to a test hook.
  `lr_doc.c`: per-page display-list LRU cache (8 slots, dropped on every `lr_layout`), document refcount (jobs keep a closed doc alive).
  Test builds use a counting MuPDF allocator + live counters (`src/lr_test_api.h`, test-only exports).
- Verified: `bash scripts/verify.sh --native` 33/33, three consecutive runs; `bash scripts/verify.sh` OK. Hand mutations all red:
  queued-cancel flag, post-render cancel checks (only `cancel_running_request` catches), free on failed post, cache drop on
  relayout, invert keep-mask, leaked display-list ref (counters → 11 tests), retain taking doc->mutex, lr_pool_stop's
  cancel-running loop. No-op MuPDF lock callbacks → caught only by 300 s CTest timeouts (parallel_documents,
  failed_post_frees_pixels, render_stress_threads), still timing-based as in T102. Reviewer: FIX → fixed → PASS.
- Decisions:
  - Reviewer MUST-FIX: `lr_render_tile_async` (UI isolate) must never wait on `doc->mutex` (held for long MuPDF work). Added a
    leaf `doc->state` lock guarding `refs`; `closed` and a `published_pages` copy are written holding both locks. Enqueue
    takes only `state`; the worker re-checks page range/closed under `doc->mutex`.
  - Every accepted request posts exactly once; refused ones post nothing. Cancel is final once the worker clears its `active`
    slot. Results for closed docs may still be LR_OK if past the display-list step.
  - `background_rgba` is 0xRRGGBBAA straight alpha; alpha 0 → transparent tile. Covers are page 0 fitted, over opaque white.
  - Build input: `dart_api_dl.c` + headers are compiled from the Flutter SDK's `bin/cache/dart-sdk/include` (BSD-3, ships
    with Flutter; not vendored, no new package). CMake now FATAL_ERRORs unless flutter is on PATH / FLUTTER_ROOT /
    `-DLR_DART_SDK_INCLUDE_DIR` is set.
- Next session should know:
  - T104/T107: the Gradle/plugin CMake build must find the Dart SDK headers (see above) — consider vendoring dart_api_dl.c
    under third_party if Android's CMake can't see Flutter.
  - The shipped configuration (no `LR_TEST_POST`) has never been built; only the test build has.
  - A tile queued before a re-layout renders the NEW layout's page if that index still exists — the Dart side must tag
    requests with a layout generation and drop stale results.
  - Display-list cache is bounded by count (8/doc), not MB (DESIGN wants MB budgets); scanned/comic lists pin images
    outside the MuPDF store and aren't flushed on Android pause. Needs a flush/trim entry point later.
  - Not tested: a worker posting LR_E_RENDER (no fixture fails to interpret). NITs left: display-list build takes no cookie;
    `cookie.abort` read unlocked by MuPDF (by design; TSan would flag); `lr_doc_close` doesn't abort its running jobs.
    Shutdown tests still use a 100 ms grace after the pool detaches (can fail, never pass, falsely under load).
  - ASan/TSan never run. `app/assets/brand/logo x2.png` was modified in the working tree before this session (110 KB →
    22 KB, origin unknown); left uncommitted and untouched for the owner.

## 2026-12-13 09:24 · T104 reader_ffi plugin: bindings + open/info on Windows
- Did: `packages/reader_ffi` from `flutter create --template=plugin_ffi` (example/, sample C, README/LICENSE/CHANGELOG dropped),
  added to the pub workspace. `src/CMakeLists.txt` add_subdirectory's `native/libreader`; `windows/CMakeLists.txt` bundles
  `libreader.dll`. `lib/src/bindings.g.dart` generated by ffigen (all 24 LR_API functions) via
  `bash native/scripts/generate_ffi_bindings.sh`. `ReaderEngine.start/open/dispose` + `BookDocument.info/layout/pageToLocation/
  locationToPage/pageSize/close` → domain types; `ReaderException(ReaderError, message)`.
- Verified: `bash scripts/verify.sh` OK, `--changed` OK (reader_ffi 29 tests, native 33/33); reader_ffi tests also pass under
  `--test-randomize-ordering-seed` 1–4. Fixture test is driven by every key of fixtures/expected.json. Hand mutations red:
  stale info after layout, swapped page size, shutdown on every dispose. `flutter build windows --debug` in app/ with
  reader_ffi temporarily added as a dependency (reverted; T106 adds it) built and bundled a 42 MB Debug `libreader.dll` —
  the shipped (non-LR_TEST_POST) config now builds, incl. Dart SDK header discovery under Flutter's CMake. Reviewer: FIX → PASS.
- Decisions:
  - One long-lived helper isolate per engine makes EVERY lr_* call (incl. lr_init/open/close/shutdown), FIFO — this is what
    keeps `lr_doc_close` from running concurrently with other calls on that doc, and keeps lr_last_error on the failing thread.
    Tasks are sendable closures; build them in top-level functions (a closure inside a method/test can capture unsendable
    context — `HelperIsolate.run` then fails with ArgumentError; covered by a test).
  - `root_ffi.dart` `rootFfiCall` is the only non-helper path to libreader; asserts (debug) if a call takes > 1 ms. Unused in
    T104 (no root calls yet); meant for lr_render_tile_async / lr_cancel / lr_free_pixels in T105. `helperBindings` throws off-helper.
  - lr_init/lr_shutdown are process-wide: live engines are counted and init/shutdown serialised; libreader shuts down only when
    the last engine is disposed. A second engine's workerThreads/storeLimitBytes are ignored (lr_init keeps the first's).
  - Only the T104 subset of `BookDocument` is declared; T105/T108/T109 add renderTile/pageText/…/cover to the interface.
  - `pageSize` returns `dart:ui` Size (domain has no Size). `info` is cached, refreshed by `layout`, readable after close.
  - Native strings decoded with `allowMalformed` (lr_last_error is byte-truncated; metadata is arbitrary).
  - Dependencies: `ffi ^2.1.3` (dependency), `ffigen ^23.0.0` (dev; pulls hooks, code_assets, native_toolchain_c, dart_style,
    record_use, process, platform, quiver, yaml_edit transitively). Vetting: both were put there by the Flutter SDK's own
    plugin_ffi template, resolve from pub.dev, and are dart-lang/native packages; the pub.dev publisher could not be checked
    from this session (MCP search tool not permitted) — owner may confirm publisher `dart.dev` in a later session.
    ffigen 20 (the template's pin) downgraded cli_util/coverage/package_config workspace-wide, hence 23.
- Next session should know:
  - libclang: there is no LLVM / VS clang / NDK libclang on this machine. The generator script uses the PyPI `libclang` wheel
    in the owner's Python 3.11 (`import clang`). Pass a path or set LIBCLANG_PATH otherwise. ffigen 23 warns the YAML config is
    deprecated (still works).
  - Dart tests load libreader from `packages/reader_ffi/build/libreader-host/Release/libreader.dll`, built by the test's setUpAll
    with cmake (`test/support/host_libreader.dart`; first build ~25 s). Only engine_test.dart builds it — if more test files need
    the DLL, share/lock the build (files run in parallel). `debugLibreaderPath` (src/native_library.dart) is the override.
  - Plugin CMake can't rely on its own path on Windows (Flutter reaches plugins via a junction CMake doesn't resolve); it walks up
    from `CMAKE_SOURCE_DIR` to find native/libreader, or takes `-DREADER_FFI_LIBREADER_DIR`. android/build.gradle is untouched
    template (AGP 9.3.1, compileSdk 36, minSdk 24) — T107 must fix (minSdk 26, NDK, 16k pages already in src/CMakeLists.txt).
  - Engine dispose with a dead helper isolate: dispose fails (helper stops anyway); _live already decremented. Fine until T105.
  - `app/assets/brand/logo x2.png` is still modified in the working tree (pre-existing, owner's); left uncommitted again.

## 2026-12-13 14:23 · T105 reader_ffi: renderTile → ui.Image via NativePort
- Did: resumed a crashed session's uncommitted T105 work (inspected, kept, finished). `BookDocument.renderTile` →
  `TileRequestHandle` (`image`, `cancel()`); one `TileRouter` per engine owns a single RawReceivePort dispatching by
  request id and frees every posted pixel buffer exactly once. ui.Image via `ImmutableBuffer.fromUint8List` over the
  native view + `ImageDescriptor.raw` (rowBytes = stride), then `lr_free_pixels`. `cover()` runs `lr_render_cover` on the
  helper isolate → `CoverImage` (reader_ffi type, RGBA, opaque). Reflowable `layout` cancels tiles in flight; tiles asked
  for during a layout wait for it. Doc close cancels its tiles; engine dispose waits for every result before closing the port.
- Verified: `bash scripts/verify.sh` OK, `--changed` OK (reader_ffi 43 tests); seeds 1–4, 7, 11, 23 green. New
  `render_test.dart` runs against libreader's test build (`buildHostLibreader(counting: true)`, `build/libreader-counting`)
  and asserts pixel buffers/jobs/docs return to 0 after every test (`lr_test_get_counts`). Cancel storm (300 tiles), every
  fixture's tile size, premultiplied pixels, range/argument errors, close/dispose/layout races, cover box 1..8192.
  Zone test was RED before the fix below. Reviewer: FIX → PASS.
- Decisions:
  - `debugTimedRootCall` now REPORTS an over-budget call to `Zone.current.handleUncaughtError` instead of throwing (the
    native call already happened; throwing would corrupt bookkeeping). The port handler is bound with
    `Zone.current.bindUnaryCallbackGuarded` — RawReceivePort handlers otherwise run in the root zone and a slow
    `lr_free_pixels` report would escape the test/app zone. `debugRootFfiBudget` (src, test override) feeds rootFfiCall.
  - `warmUpRootFfi()` at engine start makes 4 untimed no-op calls so lazy symbol lookup doesn't count against 1 ms.
  - Request ids: random 31-bit prefix << 32 per isolate (lr_cancel ids are process-wide; hot restart keeps the pool).
  - `layout/pageSize/pageToLocation/locationToPage` are no longer `async` so a closed doc throws StateError synchronously,
    as the interface docs say (4 T104 assertions tightened accordingly).
- Next session should know:
  - `ImmutableBuffer.fromUint8List` copies into the engine — "no extra copy" means none on the Dart heap only.
  - Cover pixels are copied twice (Dart list on helper, then isolate hop); TransferableTypedData would save ~2 MB. Unfixed.
  - Two test builds of libreader now exist (libreader-host, libreader-counting); first run of each takes ~25 s.
  - Stale-result tagging by layout generation is handled by cancelling on layout (reflowable only); fixed-layout keeps tiles.

## 2026-12-13 14:49 · T106 Tracer bullet: show page 1 of an EPUB and a PDF on Windows
- Did: dev-only route `/dev/engine-probe` (registered when `!kReleaseMode`) → `app/lib/dev/engine_probe_screen.dart`
  lists the repo's fixtures; a tap opens one, lays it out (400×600 pt, 16 pt), renders page 1 (index 0) as 256 px tiles
  (edge tiles cropped) and shows them. Logic lives in `app/lib/dev/engine_probe.dart` (`EngineProbeController`,
  `renderFirstPage`, `locateProbeFixtures` via `Isolate.run`). One open at a time, serialised; stale results disposed;
  a failed tile cancels the rest; `shutdown()` closes the doc and disposes the engine.
- Verified: `cd app && flutter test integration_test/engine_probe_test.dart -d windows` green 7 runs (real app →
  route → libreader; asserts tiles cover the page exactly, >1 tile, ink pixels > 0, page count). Widget tests with a fake
  engine (`app/test/dev/engine_probe_screen_test.dart`, 8 cases incl. quick re-pick and tile failure).
  `bash scripts/verify.sh` OK. Reviewer: PASS (should-fixes applied: eager `_owned`, stale-pick test, fixture-locator error shown).
- Decisions:
  - App deps: `domain`, `reader_ffi` (workspace) + `integration_test` (Flutter SDK, dev) — no third-party packages, no Riverpod
    for this temporary probe. `app/windows/flutter/generated_plugins.cmake` now lists reader_ffi (generated).
  - `probePaperRgba = 0xFFFFFFFF` is the one raw colour value in app/ (engine render param; design_system is empty). T203's
    reader themes should supply it.
  - EPUB case uses alice-in-wonderland.epub: pride-and-prejudice.epub page 0 renders fully blank at this layout (cover is
    page 1). T109's cover (renders page 0) must handle this — lr_tests.c already notes it.
- Next session should know:
  - Under flutter_test fake async, create controllers/futures inside the test body, not setUp (setUp futures belong to the
    real zone and never complete under pump). Fake ui.Images: `PictureRecorder` + `Canvas` + `toImageSync`.
  - `material_ui` replaces `package:flutter/material.dart` (deprecated, analyzer infos fail verify) — import it in app/.
  - The integration test needs the Windows runner build (~20 s first time); verify.sh only runs it with `--full`.
  - The probe is temporary: delete `app/lib/dev/` and the route when the Phase 3 reader lands.

## 2026-12-13 19:25 · T108 Text extraction with stable chapter offsets
- Did: resumed a crashed session's uncommitted T108 work (inspected, kept, finished; T107 is blocked by T111 so 108 was
  next). `lr_page_text_get`/`lr_free_page_text`/`lr_chapter_length`/`lr_chapter_text_range`/`lr_free_string` in new
  `native/libreader/src/lr_text.c`; Dart `pageText`/`chapterLength`/`chapterTextRange` on the helper isolate. Chapter text =
  drawn chars minus whitespace/U+00AD (flow order, layout-independent) + `' '`/`'\n'` separators from a reference layout
  (fixed: the page; reflowable: a 2nd `fz_document` laid out at 100000×100000 pt, publisher CSS only). Separator glyphs have
  empty boxes, so a chapter's page glyphs spell its text exactly. Glossary: "Chapter text" in docs/CONTEXT.md.
- Fixed a flake: an over-1 ms wall-clock root FFI call (`lr_free_pixels`, ~5–20 µs normally) in the tile port handler is
  reported to the engine's zone = setUpAll's, so render_test failed `(setUpAll) [E]` at random under parallel load
  (confirmed by forcing a 1 µs budget). Engine suites now run with `hostTestRootFfiBudget` (50 ms, test/support);
  engine_test's 1 ms test sets/restores the strict budget. Production `rootFfiBudget` unchanged. Host cmake builds are
  serialised by a file lock (`build/<cfg>.lock`) since test files run in parallel processes.
- Verified: `bash scripts/verify.sh`, `--native` (39 C tests incl. `lr.chapter_text_is_stable_across_layouts`: long EPUB at
  12/22 pt + user CSS, 100 sampled glyphs), `--changed` — all OK; reader_ffi suite green 9 runs in a row. Reviewer: PASS.
  F-ENG-06 → passes.
- Decisions: libreader.md's "chapter text = concatenation of pages' text" is NOT stable (MuPDF drops wrap spaces / unused
  soft hyphens). Implemented the stable definition without editing the FINAL spec; non-blocking wording proposal in
  `harness/proposals/108-chapter-text-definition.md` (reviewer ruled it contradicts only internal-design prose, not the
  header/interface). Supervisor should apply it at the phase transition.
- Next session should know:
  - The reference doc reopens the book by `doc->path`: on Android/SAF books must be opened from a stable app-private copy,
    or every reflowable `pageText` fails with LR_E_INTERNAL (relevant to T107 and import tickets).
  - Theme/user CSS must never change WHAT is drawn (display:none, generated content, text-transform) — page text then fails
    loudly. Put that rule where theme CSS is written (design_system / layout tickets).
  - Anchors synced across devices assume the same MuPDF build + fonts (reference lines >~16k chars wrap font-dependently);
    ADR 0004's quote/prefix/suffix is the fallback.
  - Chapter-text cache is count-capped (4), not MB-capped; first pageText of a chapter per layout extracts the whole chapter
    under the doc mutex (stalls that doc's tile list builds) — measure on one-chapter books before M5.
  - U+200B counts as whitespace → becomes `' '` in chapter text (stable, but extra spaces in CJK/Thai recap/export).
- Correction (T108 entry above): "green 9 runs in a row" overstates it — most of those runs were before the budget fix
  and never reproduced the flake; ~4 green runs after it. The red run's error text was not captured, so the cause is the
  most likely one (a forced 1 µs budget reproduces the exact `(setUpAll) [E]` attribution and the `+49 -1` shape), not proven.

## 2026-12-13 19:55 · T109 Outline, search and cover — BLOCKED (public outline() needs a book id)
- Did: `lr_outline_get`/`lr_free_outline` and `lr_search`/`lr_free_hits` in new `native/libreader/src/lr_find.c`.
  Both use chapter-text offsets, so results don't depend on the layout.
  - Outline: resolved against the reference layout (fixed layout: the document itself). The target is the first
    character drawn at or below the destination's y. Levels start at 0. An entry without a target borrows its first
    descendant's target; if none has one, the entry and its subtree are dropped.
  - Search: per chapter, with the doc mutex held for one chapter at a time. Case is folded 1:1 per UTF-16 unit, and
    a whitespace run in the query matches `' '` or `'\n'`. Matches don't overlap. Chapters scanned outside the 4-slot
    cache don't evict the reader's chapters.
  - Cover: if page 0 is blank, it uses the first non-blank page among the first 4, and keeps page 0 if those fail.
  - Dart: `BookDocument.search()`. The outline is a native op behind the test-only `debugRawOutline` (not exported).
- Verified: `bash scripts/verify.sh`, `--native` (45 C tests; 6 new), `--changed`. New `reader_ffi/test/find_test.dart`
  has 11 tests: every expected.json phrase in EPUB/MOBI/FB2/PDF, upper case, maxHits, layout independence, the PDF and
  EPUB outlines, and leak counters. The Dart test now checks that the P&P cover is not blank. All 24 libreader.h
  functions have a C test and a Dart test.
  - Reviewer: no code MUST-FIX; agreed blocking is right. Applied should-fixes: cover fallback, search without a
    folded copy, tighter outline thresholds (63/63 and 16/16), and the doc note that PDF search never crosses pages.
- Decisions:
  - BLOCKED, not done. The FINAL `outline()` returns `OutlineItem(target: Anchor)`, and `Anchor.bookId` is `books.id`
    (UUIDv7, DESIGN §11), which a BookDocument never knows. `harness/proposals/109-outline-book-id.md` recommends
    `outline({required String bookId})`.
  - F-ENG-08 stays `passes: false`: 3 of its 4 steps are verified, and "outline returns entries" only at C level and
    through `debugRawOutline`.
- Next session should know:
  - To unblock (supervisor): apply the chosen option to docs/modules/reader_ffi.md, then follow "To unblock" in the
    proposal (about 15 minutes), then flip F-ENG-08. T110/T111/T112 are not blocked by this.
  - Outline cost: every entry re-extracts its chapter up to the target page, under the doc mutex. A one-chapter book
    with N TOC entries means N whole-book extractions. P&P takes about 2 s in Debug. Group entries by (chapter, page)
    before M5.
  - Outline tests don't yet exercise nested levels, the borrow/drop paths, external links or a mid-page PDF
    destination: every fixture entry is level 0 at offset 0 or under a heading. Add a nested-outline fixture or
    synthetic PDF when finishing.
  - A stale test process from an earlier session held `packages/reader_ffi/build/libreader-counting/Release/libreader.dll`
    (LNK1104). I renamed it to `libreader.dll.stale` (git-ignored build dir). If LNK1104 comes back, look for leftover
    flutter_tester processes.
- Addendum (T109, after the advisor check):
  - Added C test `outline_of_a_pdf_targets_mid_page`. A synthetic PDF's `/XYZ` destination between two lines targets
    offset 12 (an ignored y would give 0, a flipped y 23), so the fixed-layout y space is verified. 46 C tests green.
  - The reviewer saw the code before its should-fixes. `render_fitted`, the cover fallback loop and the in-loop fold
    in `find_in` were not re-reviewed (a second round could not PASS while outline() is blocked). The cover fallback
    for a later page that throws is not exercised by any test.
  - Full `bash scripts/verify.sh` re-run after all edits: OK.

## 2026-12-13 20:37 · T110 Spike: tall-page continuous layout vs paged + offset table
- Did: wrote `docs/adr/0009-continuous-layout.md`. The decision is to **fall back**: pagination at the viewport
  size, plus a page-offset table built lazily per chapter. Continuous scroll stacks the pages, cropped to their
  content. Tall pages are not adopted.
  - New `native/libreader/tests/lr_bench.c`, a test-build-only executable (EXCLUDE_FROM_ALL, not in CTest).
    Modes: `run`, `makeepub` (same text as one `<p>`-per-paragraph spine item) and `maketxt`.
  - New `native/scripts/bench_layout.sh` builds the bench in Release and runs 13 configurations. Raw output goes to
    `native/libreader/build/bench/`.
- Verified: `bash scripts/verify.sh`, `--native` (46/46), and `bash native/scripts/bench_layout.sh`.
  - Reviewer: round 1 FIX, two wrong claims in the ADR:
    - The "superlinear" result was really MuPDF's TXT `<pre>` giant-block path. The new one-chapter EPUB shows
      linear text cost.
    - "No float problem" was false: 43 pt of drift on a later tall page at 1e6.
  - Round 2 PASS after a re-measure and rewrite. Should-fixes applied. F-ENG-07 → passes.
- Decisions:
  - Fallback, because:
    - layout costs the same at any height;
    - forced page breaks leave ~99,600 pt blank pages;
    - `lr_page_size` returns the layout height, not the content height;
    - float drift on later tall pages;
    - first-tile cost and memory grow with chapter length (141 ms vs 3.8 ms; peak 77 vs 22 MB on a one-chapter book).
  - One layout signature serves both scroll and paged mode. 3000 pt bounded pages gave no clear gain.
- Next session should know:
  - **The reference layout is a tall page.** `lr_text.c` uses `LR_REF_PAGE_W/H = 100000`. On a `.txt` book (one
    `<pre>`), `lr_chapter_length` takes 8.6–12.7 s (Release, desktop); EPUBs take ~0.33 s. Fixing it changes chapter
    offsets, so decide before Phase 3 persists anchors, or drop TXT (DESIGN §3 lists it "to verify").
  - `libreader.h`'s `page_height_pt` comment ("use a very large value for tall page") is now wrong advice (FINAL).
    Fix it at the next allowed contract edit.
  - DESIGN §8.3 rule 1 is superseded by ADR 0009. Phase 3's reader uses rule 2 (the `layout_cache` table).
  - Numbers are desktop Release. Re-measure on the S25+ before M3.
- Addendum (T110, after the advisor check):
  - The ADR now says the offset table stores first offset, content top and content bottom per page. Continuous mode
    crops pages, so it needs the bounds.
  - It also says the fallback needs the same text pass to learn a chapter's extent.
  - The "gap ≤ about one line" at page joins is now an unmeasured expectation, with a Phase 3 check: cropped page
    heights must add up to the tall content height.
  - Added the non-blocking `harness/proposals/110-tall-page-wording.md`. It covers the libreader.h `page_height_pt`
    comment and DESIGN §7.3 / §8.3 rule 1 (FINAL, stale after ADR 0009).
  - Correction: bench_layout.sh runs 14 configurations, not 13.

## 2026-12-14 · Phase 1 damage control (interactive session; loop retired)
The owner stopped the loop and asked for Phase 1 to be finished interactively. State found: T101–T106, T108, T110 done;
T111 in progress with uncommitted (working) changes; T109 blocked on proposal 109; T107 and T112 not started.

## 2026-12-14 · T111 Android MuPDF build script: Windows path normalisation and safe failure path
- Did: kept the crashed loop session's uncommitted work after reading it: forward-slash normalisation of
  ANDROID_* (cygpath -m), unknown ABI → exit 2 before any work, one EXIT trap that restores the submodule and keeps
  the exit code, `--clean` builds with old objects moved aside and swaps libs in only on success.
  `native/scripts/test_build_mupdf_android.sh` (fake NDK + failing fake make; `--real` for a real build).
- Verified: fast tests 27/27; `--real` 31/31 (clean x86_64 build from a backslash SDK path, NDK unset, 90 s);
  `build_mupdf_android.sh bogusabi` → exit 2, submodule clean.

## 2026-12-14 · T109 Outline, search and cover — unblocked
- Did: applied proposal 109 option 1: `BookDocument.outline({required String bookId})` in docs/modules/reader_ffi.md
  (a FINAL spec; done under the supervisor delegation as it stood, listed in OWNER_TODO for the owner to reopen).
  Public `outline()` maps libreader's raw entries to `OutlineItem(target: Anchor(bookId, chapter, offset))`;
  `debugRawOutline` removed; find_test uses the public API; app fake implements it.
- Verified: reader_ffi find_test 11/11; `verify.sh --full`. F-ENG-08 → passes.

## 2026-12-14 · T107 Android: build reader_ffi for arm64-v8a/x86_64 and run the tracer bullet
- Did: minSdk 26 in app + plugin; `abiFilters` arm64-v8a/x86_64 in both (Flutter otherwise configures armeabi-v7a,
  for which no MuPDF exists). The untested Android branch of native/libreader/CMakeLists.txt worked unchanged.
  Probe fixtures: `app/assets/dev_fixtures/` (byte-exact copies of the alice EPUB and text-outline PDF, unit-tested)
  are extracted to `Directory.systemTemp/probe_fixtures` (app-private on Android) when the repo's fixtures/ is not
  reachable. Dev-only "Engine probe (dev)" button on the placeholder home so a person can reach the probe.
- Verified: `flutter build apk --debug` (libreader.so in both ABIs, NEEDED only libc/libm/libdl/liblog);
  engine_probe_test green 4× on emulator-5554 (bk_pixel, API 36 x86_64) and on Windows; app tests 13/13.
- Decisions: F-ENG-05 stays false. Its second step is the owner seeing it on the S25+ (OWNER_TODO).
- Next session should know:
  - `Directory.systemTemp` works on Android (app cache dir); no path_provider needed for the probe.
  - Debug APKs still contain `armeabi-v7a/libflutter.so` without libreader; build release per-ABI (Phase 10 note).
  - Only page 1 runs on Android so far; chapter text/search on device are untested (fonts, reopen-by-path).
  - Delete the probe (lib/dev, dev_fixtures, home button, its tests) when the Phase 3 reader lands.

## 2026-12-14 · T112 Harness hardening: guard bypasses, features.json check in verify, fixture integrity
- Did: git-guard strips quotes and git global options before matching (`git -C . push`, `git -c k=v push`, …) and
  parses rm arguments (split/long flags, quoted protected paths). `tool/check_features.sh` (run by every verify mode)
  fails if features.json differs from HEAD in anything but `passes`. fixtures/SOURCES.md lists SHA-256s;
  `make_fixtures.py check [DIR]` verifies them; `verify.sh --full` runs it.
- Verified: harness_selftest 46/46 (every M0 D3 bypass, sed-edited features.json, tampered fixture copy); `verify.sh --full`.
- Next session should know: the guard matches text, so a heredoc or commit message that contains "git" followed by
  "push" is blocked too. Put such text in a file.

## 2026-12-14 · M1 closed (light gate) — workflow switched to interactive chats
- Did: `harness/reviews/M1.md` (gate results, features, gaps, owner checklist); OWNER_TODO "From M1";
  `prompts.md` (prompts A–D, per-ticket routine, per-phase notes); CLAUDE.md "How work happens here" and the
  `/new-phase`, `/feedback`, `/milestone-review` commands now point at prompts.md; harness/README marks loop.sh retired.
- Verified: `verify.sh --full` OK; `flutter build windows` OK; `flutter build apk --debug` OK; emulator integration OK.
- Decisions: proposals 108/110 NOT applied. They edit FINAL docs and the session was not allowed to; owner decides.
  CURRENT_PHASE → 2 and ticket 199 done; the owner's S25+ look and F-ENG-05 remain on OWNER_TODO.
- Next session should know: start Phase 2 with prompt A. First job: rewrite ticket 201 (no mockups; see prompts.md).

## 2026-12-14 · Phase 1 close-out: reviewer findings
- Reviewer (50a7de5^..972803d): T111 PASS, T107 PASS, T112 PASS; T109 and the cross-cutting MUST-FIX were the missing
  PROGRESS entries, already written in da75362 (outside the reviewed range).
- Applied SHOULD-FIXes: git-guard also catches `/usr/bin/git`/`git.exe`, backticks, tabs, quoted option values
  (`-C "D:/a b"`), `VAR=1`/`env`/`xargs` before rm, and `find <protected> -delete`; `rm -rf ./build` and `~/x` are no
  longer false positives (self-test 60/60). Build script: restores objects left in `.old` by a killed run; lib swap
  keeps the old libs until the new ones are in place (`--real` 31/31). Probe doesn't rewrite an extracted fixture
  of the same size. `.gitattributes`: fixtures/*.md and *.json diff as text.
- Not done (noted): dev fixtures ship in release until Phase 3 deletes the probe; check_features.sh compares with HEAD,
  so a non-`passes` change committed together with a flip is not caught later (post-edit hook + reviewer cover it);
  `git commit -n` is not blocked (no git hooks exist).

## 2026-12-14 · Owner decisions: proposals applied, harness/loop removed, two project reviews (ADR 0010)
- Did: the owner approved proposals 108 and 110. Applied them to docs/modules/libreader.md ("Text": the stable
  chapter-text definition and its caveats), DESIGN §7.3 and §8.3 rule 1 (ADR 0009 wording), the `page_height_pt`
  comment in libreader.h, and the same comment in bindings.g.dart.
- Did: removed the loop and what only served it: harness/loop.sh, models.conf, prompts/, logs/, the /next-ticket,
  /new-phase, /feedback and /milestone-review commands, the Stop hook (stop-gate.sh), GUIDE.md and checklist.html.
  ADR 0010 records this and supersedes ADR 0008. Kept: tickets, features.json, PROGRESS.md, proposals,
  git-guard + post-edit hooks, verify.sh, the reviewer and evaluator subagents, /status.
- Did: prompts.md now has one copy-paste prompt per phase (2–10) plus the shared routine, closing steps, and
  "Continue a phase" / "Fix a bug" prompts. The evaluator runs only at M5 (covers phases 2–5) and M10 (6–10).
  Ticket 299 (M2) no longer expects the evaluator or mockups.
- Verified: `bash scripts/verify.sh` (incl. hook self-test 60/60) and `--native` (46/46) OK.
- Next session should know: start Phase 2 with its prompt in prompts.md. TXT support is still an open owner decision
  (the Phase 3 prompt asks).

## 2026-12-14 · Owner decision: no per-ticket reviewer
- The owner dropped the per-ticket `reviewer` subagent. Deleted `.claude/agents/reviewer.md`; CLAUDE.md, prompts.md
  (per-ticket routine step 4 is now a self-check of the diff against the ticket) and ADR 0010 updated. The only
  subagent reviews left are the evaluator at M5 and M10.

## 2026-12-14 · T201 Write VISUAL_SPEC.md (no mockups) and check brand assets
- Did: ticket 201 rewritten (no mockups); `docs/design/VISUAL_SPEC.md` written from DESIGN §6, INSPIRATIONS and the logo
  (foundations, components, reader-theme data, every screen, shells, golden conventions) and accepted by the owner.
  `app/CLAUDE.md`: golden rule now "approved golden images vs VISUAL_SPEC" + `package:material_ui` import rule.
  `docs/modules/design_system.md`: reader-theme rule (CSS never changes what is drawn), stat-tile 12 / cover 8 radii
  (owner OK), Tests line reworded. Tickets 202/203 updated (vetting + material_ui; CSS test; probe paper colour from Paper theme).
- Verified: doc-only change; `bash scripts/verify.sh`.
- Decisions (owner): logo shown only as its full tile (its teal `#0F6F6A` is asset-only, not a token); reader-theme
  header/surface/accent values as VISUAL_SPEC §4; detail title in hero, Continue straddles the sheet edge; Windows
  sidebar fixed at 248 dp (no rail); tab-bar active pill and Library logo mark kept.
- Next session should know: F-DS-04's "approved mockups" step = owner checks against VISUAL_SPEC at M2 (features.json
  wording can't change). T203 must switch `probePaperRgba` to the Paper theme.

## 2026-12-14 · T202 design_system: tokens, gradients, typography, golden infra
- Did: `BkColors/BkRadii/BkSpacing/BkShadows/BkMotion/BkSizes` (tokens.dart), `BkGradients` (brand, brandVertical, hero),
  `BkText` roles + `BkFonts` + `ReaderFont(s)` (typography.dart), `BkTheme.dark()/light()` stub, `package:design_system/testing.dart`
  (`loadDesignSystemFonts`, `GoldenSurface`, `goldenApp`). Eight OFL families bundled in `assets/fonts/` with licences and
  `SOURCES.md` (upstream path, pinned commit, SHA-256). Type-specimen golden checked by eye.
- Verified: `bash scripts/verify.sh --changed` (33 tests). The colour test parses the §6.1 table out of `docs/DESIGN.md`.
  F-DS-01 flipped to passing.
- Decisions: fonts are variable (wght axis via `fontVariations` as well as `fontWeight`), OpenDyslexic static; Barlow Condensed
  not bundled (DESIGN names it only as a fallback; owner OK'd). Roles carry no colour. Added `material_ui: ^1.1.0` to
  design_system (same constraint as app, already in the repo); no new packages otherwise. Fonts vetted with the
  dependency-vetting skill and approved by the owner: Google Fonts official repo + antijingoist/opendyslexic (both OFL).
- Next session should know: font families resolve as `packages/design_system/<Family>`; `loadDesignSystemFonts` tries the
  dependent-package asset key first, then the package's own, but the dependent path is untested until T206 (app goldens).
  The gallery `example/` dir is excluded from `verify.sh`'s package list. Literata's `opsz` axis is left at its default.

## 2026-12-14 · T203 design_system: reader themes + user CSS
- Did: `ReaderTheme` ×6 (`ReaderThemes.ink/oled/paper/sepia/dusk/moss`, defaults Ink / light Paper), `ReaderTypography`
  (Literata 20, 1.6, margins 28 pt, indent 1.5 em), `toUserCss(theme, typography)`. `app/lib/dev/engine_probe.dart` no
  longer has a raw colour: `probePaperRgba` comes from `ReaderThemes.paper.engineBackgroundRgba`. `app` now depends on `design_system`.
- Verified: `verify.sh --changed` (design_system 47 unit tests: DESIGN §6.4 table parsed from the doc, §6.1-style value
  checks, forbidden-CSS regex for all 6 themes × 6 fonts). New `app/integration_test/reader_theme_css_test.dart` on Windows
  (4/4): Ink and Paper pages have the theme background at the corners, the theme text colour, and ≥ 26 px margins; without
  CSS the text colour differs; and under every theme's CSS a chapter's page glyphs still spell `chapterTextRange` exactly
  (mutation-checked: a `p::before{content:"X"}` made it fail). Probe integration test still green (6/6). F-DS-02 → passes.
- Decisions: additive fields beyond the module's `ReaderTheme {…}` list: `headerRule` (nullable; OLED's 1 dp rule, VISUAL_SPEC §4),
  getters `dim` and `engineBackgroundRgba`; `ReaderFont.isSerif` (generic CSS fallback). The probe test's "ink pixel" check
  now compares with the Paper background (the old `< 250` threshold would have counted every Paper pixel as ink).
  Margins/size are in pt: 1 pt = 1 dp at scale 1.
- Next session should know: **fonts**: `toUserCss` names the font (`"Literata", serif`), but libreader has no font-loading API, so MuPDF
  can only use fonts it can already find; the bundled TTFs are Flutter assets. The CSS-chosen font is NOT yet proven to render
  (the tests don't assert the family). Phase 3 (reader) needs a way to hand font files to MuPDF (likely a libreader change,
  so a proposal). `chapterText` is layout/CSS-independent by design; the drawn-text check uses page glyphs.
  The integration test is not in `verify.sh --changed`; it runs in `--full` (and by hand: `cd app && flutter test integration_test -d windows`).

## 2026-12-14 · T204 Components batch 1 with goldens
- Did: `RoundIconButton`, `SectionCaps` (+`.section`), `OrnamentDivider` + `OrnamentIcon` {spectacles, openBook, quill, bookmark}
  (original stroke painters), `GradientProgressBar`, `Ribbon`, `CoverCard` (image / fallback tile / ribbon + % / `lifted`), and a
  shared `Pressable` (press, hover, keyboard focus ring, 48 dp hit area, disabled, reduce-motion helpers). Goldens in
  `packages/design_system/test/goldens/` (round_icon_button, section_caps, ornament_divider, ornament_icons_large,
  gradient_progress_bar, ribbon, cover_card), each checked by eye against VISUAL_SPEC §3. 24 component tests.
- Verified: `verify.sh --changed` green. Goldens are generated with `flutter test --update-goldens` and must be reviewed by eye.
- Decisions: components take `Icons.*` from `package:material_ui` (design_system now has `uses-material-design: true`).
  `GoldenSurface` no longer centres; pump with `goldenApp(...)` (top-left aligned, so it wraps its child).
  `makeTestCover` (in `testing.dart`, inside `tester.runAsync`) draws a synthetic cover for goldens.
- Next session should know: `flutter test` does not register the SDK's `MaterialIcons` font, so icons were tofu boxes in the
  first golden; `loadDesignSystemFonts()` now loads it too, so call it in `setUpAll` of every golden test (also in `app/`).
  Pressed/hover states are tested by `tester.startGesture`. `Pressable` once expanded to fill loose constraints (a `Center`);
  fixed with `widthFactor/heightFactor: 1`: keep that in mind for any new tappable wrapper.

## 2026-12-14 · T205 Components batch 2 + gallery
- Did: `ContinuePill` (72 dp, brand glow behind, pill and play button both open), `BottomSheetSurface` (+ `scrim`,
  `color` for reader-theme surfaces), `StatTile`, `FloatingTabBar` (+ `TabItem`, includes the search button, 16 dp side insets;
  at 412 dp the bar is 304 wide), `SideNav` (+ `SideNavDestination`, `SideNavShelf`; fixed 248 dp; the destinations+shelves list is
  a lazy flattened `ListView.builder`, Settings pinned). Goldens for each (continue_pill, bottom_sheet_surface, stat_tile,
  floating_tab_bar, side_nav), each looked at by eye against VISUAL_SPEC §3.7, 3.9–3.12. Gallery app in
  `packages/design_system/example/` (Windows runner; now a workspace member).
- Verified: `verify.sh --changed` green (93 design_system tests incl. new `every_component_has_golden_test`, which reads the
  component list from `docs/modules/design_system.md` and checks a golden exists for each); `cd packages/design_system/example &&
  flutter test` (gallery shows every component) and `flutter build windows --debug` OK. F-DS-03 → passes.
- Decisions: `SideNav.logo` is a `Widget?` (the app supplies its asset in T206; null draws a `tealDeep` stand-in), since
  design_system cannot reach `app/assets`. Shelf names are shown as given (the caller builds "Fiction / Classics").
  Tabs/rows wrap their drawn content in `ExcludeSemantics` so a screen reader hears the label once. Added `packages/design_system/example`
  to the root workspace (needed so `resolution: workspace` works); `verify.sh` still skips it, so run its test by hand.
- Next session should know: hover highlights only appear in Flutter's "traditional" focus mode; in widget tests set
  `debugDefaultTargetPlatformOverride = TargetPlatform.windows` (see side_nav_test). The tab bar's bottom 12 dp safe-area gap and
  the pill's placement are the shell's job (T206). No ESC/Ctrl K handling lives in `SideNav`; the shell does shortcuts.

## 2026-12-14 · T206 Adaptive app shell
- Did: `app/lib/shell/` — `FormFactor` + `formFactorFor(platform, width)` (Windows always desktop; Android desktop from 840 dp) exposed as
  `formFactorProvider`, overridden by `FormFactorScope` (in `MaterialApp.router`'s builder); `AppDestination` enum; go_router
  `createRouter()` with a `ShellRoute` (Home, Library, Vault, Stats, Search, Settings, 120 ms fade) and the dev probe at
  `/dev/engine-probe` (non-release); `ShellScaffold` (phone: pill + `FloatingTabBar`+search; desktop: `SideNav` with the real logo
  asset + pill at the bottom of the content, min(560, content−64) wide, 24 above the edge); placeholder screens under
  `lib/features/*` with the §5.1 top bar; fake `continueReadingProvider` (null hides the pill). `BoooookkkssApp` now takes
  `overrides` and `initialLocation`.
- Verified: `verify.sh --changed` green; app tests incl. `test/shell/*` (every destination reachable on phone and desktop,
  pill hidden, 172/88 bottom inset, sidebar fixed 248 in a 700 dp window, 900 dp Android = desktop layout); goldens
  `test/shell/goldens/shell_phone.png` (412×915) and `shell_desktop.png` (1440×900) looked at by eye against VISUAL_SPEC §5.11;
  `flutter test integration_test/engine_probe_test.dart -d windows` 2/2. The dependent-package font path now works in `app/` tests.
- Dependencies (owner approved in chat): `go_router ^18.2.0` (publisher flutter.dev, flutter/packages repo) and
  `flutter_riverpod ^3.5.0` (rrousselGit/riverpod; riverpod.dev publishes `flutter pub add flutter_riverpod`).
- Decisions: Search and Settings are routes inside the shell (bars stay; no tab highlighted: `selectedIndex` −1). The shell reports the
  space under the content as `MediaQuery.padding.bottom` (172 with the pill, 88 without, plus the system inset) so screens pad scroll
  views with it. The Home placeholder carries the dev "Engine probe" link; the probe is opened with `context.push(engineProbeRoute,
  extra: controller)` (T106's tests updated). The pill's tap is a no-op until the reader exists (Phase 3). Riverpod 3 needs
  `package:flutter_riverpod/misc.dart` for `Override`; overrides cannot change length between builds.
- Next session should know: F-DS-04 stays `passes: false` — its last step is the owner's check at M2. T207 (icon + splash) is next;
  then T299 (milestone). `app/pubspec.yaml` now bundles `assets/brand/`.

## 2026-12-14 · T207 App icon and splash from brand assets
- Did: `tool/make_brand_assets.py` (Pillow, a script, no new package) generates from `app/assets/brand/logo x2.png`: Android adaptive
  foreground (glyph only, teal keyed to transparent, diagonal fitted into the 66 dp safe zone; also the monochrome layer) +
  `mipmap-anydpi-v26/ic_launcher.xml` (background `#0F6F6A`), legacy `ic_launcher.png`, the pre-12 splash (`launch_background` =
  `ink` + `launch_logo` tile 120 dp tall, radius 12 %), the Android 12+ splash (`values-v31`/`values-night-v31`: ink background,
  foreground on the teal circle), and the Windows `app_icon.ico` (256/64/48/32/16, tile 92 % of the canvas, radius 22 %).
- Verified: `flutter build windows --debug` and `flutter build apk --debug` OK; the APK contains the adaptive icon and `launch_logo`
  at every density. Not yet seen on a device: look at it on the emulator in the M2 gate.
- Decisions: Windows has no splash beyond the native window (Flutter paints its first frame at once; a fake splash would only delay
  it); say if you want one. `values/colors.xml` holds two hex values (logo teal, and `ink` copied from `tokens.dart`): Android
  resources cannot read Dart tokens.
- Next session should know: F-DS-05 is flipped after the emulator check in the M2 gate. T299 is the milestone ticket.

## 2026-12-14 · M2 gate (waiting for the owner's check)
- Gate: `verify.sh --full` OK; `flutter build windows` (Release) OK; `flutter build apk --debug` OK; app integration tests on
  emulator-5554 (bk_pixel): 6/6 (engine probe 2, reader theme CSS 4). Looked at on the emulator: launcher icon (adaptive, teal circle
  mask), Android 12+ splash (ink + logo on the teal circle), and the shell (Home, Library tab): pill, floating tab bar, search button.
  Windows exe icon extracted and checked. F-DS-05 → passes.
- Gotcha: `flutter test integration_test -d <emulator>` leaves the *test* APK at `build/app/outputs/flutter-apk/app-debug.apk`; it
  shows the splash forever if installed by hand. Rebuild with `flutter build apk --debug` before installing.
- Open: F-DS-04's last step ("matches the approved mockups" = VISUAL_SPEC) is the owner's check; F-DS-04 stays `passes: false` until then.

## 2026-12-14 · M2 accepted
- Owner reviewed the gallery and the shell (Windows and Android) against VISUAL_SPEC and accepted. F-DS-04 → passes (all of F-DS-01..05 pass).
- Gate (run before acceptance): `verify.sh --full` OK; `flutter build windows` OK; `flutter build apk --debug` OK; emulator integration tests 6/6.
- Carried into Phase 3: the CSS-chosen reader font is not yet proven to render in MuPDF (libreader has no font-loading API; likely a
  proposal); `SideNav`/shell have no Ctrl K handling yet; the pill's tap is a no-op until the reader exists; the dev probe (and its
  Home link) is deleted when the reader works.

## 2026-12-14 · Phase 3 kickoff
- Owner decisions: TXT dropped (ADR 0011); a book opened by path gets a real `books` row (UUIDv7, upsert by partialHash) that
  Phase 4 reuses; books are opened with a file picker + Home recents until Phase 4 (Android copies into app storage);
  the last used reader prefs become the default for books not yet opened. Proposals 302 (`lr_register_font`, fixes the
  stale tall-page comment) and 303 (`layoutSignature(height:)`) approved; applied by T302/T303. New deps approved in
  principle (vetted when added): drift, drift_flutter, drift_dev, build_runner, uuid, file_selector, path_provider.
- Specs: data (Phase 3 repos) and reader FINAL; domain Phase 3 types stubbed in `src/reading.dart` (UnimplementedError until T303).
- Tickets 301–318, milestone 399.

## 2026-12-14 · T301 Drop TXT support (ADR 0011)
- Did: ADR 0011; DESIGN §3 lists TXT as not supported; ADR 0009's follow-up marked closed; `refuseUnsupported(DocInfo)`
  in `app/lib/features/reader/supported_formats.dart` throws `UnsupportedFormatException` for TXT.
- Verified: `verify.sh --changed` OK; `test/features/reader/supported_formats_test.dart`.
- Decisions: `BookFormat.txt` stays in the FINAL enum; refusal is the reader's job (T306 calls it after open).
- Next session should know: Markdown/Office stay "to verify"; nothing in Phase 3 depends on them.

## 2026-12-14 · T302 Register bundled reader fonts with MuPDF
- Did: proposal 302 applied. C `lr_register_font` (`src/lr_fonts.c`): a process-wide registry of font files (fz_buffers) behind its
  own mutex, served through `fz_install_load_system_font_funcs` on the base context (clones share it); family matched
  case-insensitively; a missing style uses the closest registered one with fake bold/italic; released with the base context.
  Dart `ReaderEngine.registerFont` (helper isolate). App `installReaderFonts` (`app/lib/features/reader/reader_fonts.dart`) copies
  design_system's reader font assets into a cache dir (writes on a background isolate) and registers each face; T306 calls it.
- Verified: `verify.sh` and `verify.sh --native` OK (48 C cases); new C cases `register_font_validates_arguments`,
  `registered_font_changes_layout_not_text` (mutation-checked: a no-op loader makes it fail; built-in 1414.2 vs Lora/Manrope
  widths differ); Dart `packages/reader_ffi/test/fonts_test.dart` (Raleway changes glyph widths, same text/offsets; error
  mapping); `app/test/features/reader/reader_fonts_test.dart`.
- Decisions: the tests compare glyph boxes from page text (what the font changes), not tile pixels. Variable fonts (Lora,
  Literata, ...) are registered once; MuPDF uses their default instance and synthesises bold. The header's tall-page comment had
  already been fixed by proposal 110. Regenerate bindings with `bash native/scripts/generate_ffi_bindings.sh` (not plain ffigen:
  no libclang on PATH).
- Next session should know: fonts are cached per document by MuPDF's HTML font set, so register before opening books
  (readerEngineProvider does it at start). The CSS family is `ReaderFont.family` (e.g. `AndadaPro`, no space).

## 2026-12-14 · T303 Domain: reader prefs, page-offset table, Book, progress, signature height
- Did: `packages/domain/lib/src/reading.dart`: `ReaderPrefs` (defaults = design_system's: Ink, Paper/Ink toggle, Literata 20 pt,
  1.6, 28 pt, scroll, fit width; JSON with per-key fallback), `PageExtent`, `ChapterPages` (`contentHeight`, `pageForOffset`,
  `lastPage`, versioned big-endian blob), `Book`, `BookProgress` (value equality). Proposal 303 applied: `layoutSignature(height:)`,
  tag `ls2`.
- Verified: `verify.sh` OK; `test/reading_test.dart` (pageForOffset against a linear scan, blob round trip and rejection);
  `ls2` goldens computed independently in Python (the same script reproduces the old `ls1` golden).
- Decisions: `pageForOffset` never returns an empty page (blank P&P page 0): it returns the last page with text starting at or
  before the offset, else the first page with text. `PageExtent`/`ChapterPages` validate (bottom ≥ top, offsets non-decreasing,
  ≥ 1 page), so they are not const. Offsets stored as float64 (tiny blobs; no precision loss).
- Next session should know: `ReaderPrefs.defaults` duplicates design_system's defaults by value (domain can't import it); T312
  should test they agree.

## 2026-12-14 · T304 data: drift schema v1
- Did: `packages/data/lib/src/tables.dart` (all 16 DESIGN §11 tables; `Synced`/`SyncedRecord` mixins give `id`, `hlc` '',
  `deleted`, `deviceId`), `database.dart` (`BkDatabase`, schema 1, `PRAGMA foreign_keys = ON`, device id = UUIDv4 in `sync_state`
  made on first open; public `AppDatabase.open(path)` via `NativeDatabase.createInBackground` / `inMemory()` / `close()`).
  Schema dump `drift_schemas/app/drift_schema_v1.json` (`build.yaml` + `dart run drift_dev make-migrations`) and helpers in
  `test/drift/app/generated/` (excluded from analysis).
- Verified: `verify.sh` OK; `test/database_test.dart` (every table exists, device id survives reopen of a file DB),
  `test/drift/app/schema_test.dart` (SchemaVerifier: the code creates exactly v1).
- Dependencies (owner approved 2026-12-14; vetted against upstream): `drift ^2.36.0`, `uuid ^4.7.0`, `meta`, dev `drift_dev ^2.36.0`,
  `build_runner ^2.17.1`. Publishers: simonbinder.eu (drift, drift_dev; drift.simonbinder.eu/setup is the install source),
  yuli.dev (uuid, github.com/Daegalus/dart-uuid), tools.dart.dev (build_runner). `drift_flutter` NOT added: `sqlite3` 3.9.3
  ships SQLite through build hooks, so `data` stays pure Dart (`dart test` works); data.md updated to say so.
- Decisions: timestamps are integer ms since epoch (UTC) columns, not drift DateTime (seconds). Additions to §11 for Phase 3:
  `progress.updatedAt` + `deviceId`, `layout_cache.writtenAt` (prune order), `settings.deviceId`, `recaps.deviceId`; link tables
  (collection_books, book_tags) are synced records with their own id + a unique pair.
- Next session should know: regenerate with `dart run build_runner build` (in packages/data); after a schema change bump
  `schemaVersion`, run `dart run drift_dev make-migrations` and `schema generate`. sqlite3's hook may download a prebuilt SQLite
  at Flutter build time (check `flutter build apk` in T306). Repos are T305; `AppDatabase` has no repo getters yet.

## 2026-12-14 · T305 data: Books, Progress, Settings, LayoutCache repos
- Did: `packages/data/lib/src/repos_impl.dart`: drift implementations; `AppDatabase.books/progress/settings/layoutCache`.
  `ensureOpened` is one transaction (select by hash → insert UUIDv7 row or update lastOpenedAt/title/author, upsert book_files).
  `prune` is one SQL statement (keep the N signatures with the newest `writtenAt`). Synced writes go to the OpSink
  (books, progress, settings); layout cache never does. Drift row classes renamed `*Row` (`BookRow`, ...) so they don't clash
  with domain types (schema dump unchanged).
- Verified: `verify.sh --changed` OK; `test/repos_test.dart` (idempotent by hash, title kept when null, moved path, recents
  order + limit + stream updates, progress/settings upsert + watch, layout cache keyed lookups, prune keeps fresh signatures and
  other books, op sink recording).
- Next session should know: `AppDatabase.open` needs a real file path: the app gets it from path_provider (T306).

## 2026-12-14 · T306 Open a book: picker, recents on Home, reader route, continue pill
- Did: `features/reader/reader_providers.dart` (support dir, `appDatabaseProvider` = `<support>/boooookkkss.sqlite`,
  `readerEngineProvider` starts the engine and installs reader fonts into `<support>/fonts`, `bookOpenerProvider`,
  `recentBooksProvider`, `bookProgressProvider`, `pickBookFileProvider` (file_selector; Android: no type filter)).
  `book_opener.dart`: `EngineBookOpener` + `hashAndPlace` (partial hash and the Android copy to `<support>/books/<hash>.<ext>` on
  a background isolate; refuses TXT; `ensureOpened` with engine title/author). `reader_screen.dart`: route `/read/:bookId`
  (full screen, outside the shell), `openedBookProvider` (autoDispose; closes the doc), placeholder `ReaderBody` (title only;
  T309 renders pages). Home: "Open a book…" + recent books. Pill: real data (most recent book + its progress), opens the reader.
  `reader_style.dart`: ReaderPrefs → design_system theme/typography/user CSS.
- Verified: `verify.sh` OK; app widget tests (Home open flow, recents, pill tap, continueReadingProvider, prefs defaults agree
  with design_system); `integration_test/open_book_test.dart -d windows` (real path_provider + drift + engine + fonts);
  `flutter build windows --debug` and `flutter build apk --debug` OK (APK has libsqlite3.so and libreader.so for each ABI).
- Dependencies (owner approved 2026-12-14): `file_selector ^1.1.0`, `path_provider ^2.1.6` (both publisher flutter.dev, repo
  github.com/flutter/packages; install line `flutter pub add <name>` from their pub.dev install tabs); app now depends on `data`.
- Decisions: the pill caption is "Continue reading · N %" (pages depend on the layout); shell goldens regenerated and checked
  by eye. `android/gradle.properties`: `kotlin.incremental=false` (Kotlin incremental caches fail when the pub cache is on C:
  and the project on D:; file_selector_android broke the build). Widget tests use `test/support/app_overrides.dart` (no plugins,
  no DB) and `test/features/reader/fakes.dart` (fake engine/document).
- Next session should know: the reader shows only the title until T309. The Android picker path behaviour was not checked on a
  device; the opener copies whatever path it gets.

## 2026-12-14 · T307 Page geometry: per-chapter page-offset table + cropped-heights test
- Did: `app/lib/features/reader/page_geometry.dart`: `PageGeometry` + `DocPageGeometry` (chapter tables built lazily from page
  text, cached in memory and in `LayoutCacheRepo` by signature; content box = non-separator glyphs ∪ image blocks; a page
  without text takes the next text offset, or the chapter length; fixed layout = one uncropped page per chapter; `locate`/`anchorAt`
  via glyph boxes with an 8-page page-text LRU).
- Verified: `verify.sh --changed` OK; `test/features/reader/page_geometry_test.dart` (cropping, blank pages, cache hit on a new
  geometry = no page text calls, locate/anchorAt inverse, end-of-page → next start, fixed layout);
  `integration_test/page_geometry_test.dart -d windows` (P&P chapter 11, real engine).
- **Measured (ADR 0009's open item):** chapter 11, publisher CSS only. Phone 400×700 @ 12 pt: tall 15,441.1 pt, cropped sum
  15,514.0 pt over 25 text pages (+2.9 pt per join). Desktop 700×900 @ 14 pt: tall 11,992.9 pt, cropped 12,031.8 pt over 15 pages
  (+2.8 pt per join). Joins ADD ~3 pt instead of losing up to a line: glyph boxes (ascender→descender) are taller than the line
  pitch, so a cut counts the overlap twice. Visually a join is a line pitch plus ~3 pt; no clipping. (ADR 0009's 15,491.6 /
  12,057.7 were measured differently: about 50–65 pt more, likely bottom from page top.) The test asserts |difference| ≤ one font
  size per join.
- Next session should know: geometry needs the doc laid out at the signature's params first; the controller (T309/T310) owns
  that and computes the signature. Only cropped *reflowable* pages; PDFs are shown whole.

## 2026-12-14 · T308 Tile cache (MB-capped LRU) and tile widget
- Did: `features/reader/tile_cache.dart`: `TileKey` record (layout, page, scale, y, h, invert, background), `LruTileCache`
  (byte cap, LRU, hands out `ui.Image.clone()`s so eviction never disposes an image being painted), `tileCacheProvider`
  (150 MB desktop / 100 MB Android; Android clears on `AppLifecycleListener.onPause`). `page_tiles.dart`: `PageTiles` paints a
  page cropped to [cropTop, cropBottom] pt from full-width tiles ≤ 512 device px tall, cache first, cancels renders on dispose
  or when its inputs change.
- Verified: `verify.sh --changed` OK; `test/features/reader/tile_cache_test.dart` (cap never exceeded under 20 inserts, LRU order,
  clone survives eviction, oversize tile dropped, caps per platform, tile plan at dpr 2, cache reuse = one render).
- Decisions: tiles are full page width (one column): a page is ≤ ~1400 px wide even on desktop; cheaper than a grid. The cap
  counts cache-held images only; clones held by on-screen widgets are extra (bounded by what is visible + prefetch).
- Next session should know: `bytes` is exposed for the T317 cap check.

## 2026-12-14 · T309 Continuous scroll view (EPUB + PDF)
- Did: `features/reader/reader_controller.dart`: `ReaderController` (AsyncNotifier.autoDispose.family by bookId): loads the
  opened book, prefs (`reader.book.<id>` → `reader.defaults` → built-in) and saved progress; `setViewport` lays out at the
  viewport (1 pt = 1 dp; fixed layout: no relayout), builds `chapterStarts`, `DocPageGeometry`, prunes the layout cache; `goTo`,
  `reportPosition`, chrome toggle. `ReaderState.jump` (anchor + seq) tells views to re-anchor. `readerSignature(prefs, viewport)`.
  `scroll_reader_view.dart`: centre-anchored `CustomScrollView` (pages before the anchor page grow upward, so heights that become
  known above never move the reading point), pages = `PageTiles` cropped by chapter tables (estimated 0.9 viewport until known,
  empty pages zero height), PDFs whole + fit width/page + 8 dp gap + `invertText` in dark themes, prefetch one viewport each way,
  reports the top anchor 150 ms after scrolling stops. `ReaderScreen` now shows the controller's state; centre third tap toggles
  chrome.
- Verified: `verify.sh --changed` OK; `test/features/reader/scroll_reader_view_test.dart` (layout at the viewport, cropped pages
  contiguous, anchors advance and match the view's top, PDF fit width, no relayout for fixed); `integration_test/open_book_test.dart
  -d windows` with a screenshot (`BK_SCREENSHOT=<png path>`) — Alice renders in Ink + Literata, cover image and text stacked.
- Decisions: the reader position is reported debounced (150 ms); saving it is T310. Fixed-layout dark themes set invertText here
  (T314 proves images are kept).
- Next session should know: widget tests use `test/features/reader/reader_harness.dart` (in-memory DB, fake doc, `settle()` mixes
  real async and fake-clock pumps). F-RDR-01 waits for the profile scroll test (T317).

## 2026-12-14 · T310 Position saved as anchor and restored
- Did: `ReaderController.reportPosition` saves through `ProgressRepo` 1 s after the position settles, and at once on
  pause/hide (`AppLifecycleListener`) and when the controller is disposed (reader closed); percent = page / (pages − 1) from the
  chapter table. Opening starts at the saved anchor. `setPrefs` saves to `reader.book.<id>` and `reader.defaults`, and relays
  out only when the signature changes; every relayout re-anchors on the current position. `ScrollReaderView`: a new keyed scroll
  view per jump, and the offset is set again after the first frame (the first layout clamps `initialScrollOffset` before the
  page extents are known — that bug put the anchor's page, not its line, at the top).
- Verified: `test/features/reader/position_test.dart` (saved after 1 s and restored on reopen to the same glyph at the top;
  closing saves immediately; font-size change relays out and keeps the same glyph at the top); all reader tests; verify.
- Decisions: the position is kept in plain fields so it can be flushed while the provider is disposing.
- Next session should know: in widget tests, await futures that touch drift with `ReaderHarness.resolve` (pumps while waiting);
  `tester.runAsync` around them can deadlock. Stale `flutter_tester.exe` from a killed run locks `build/native_assets/.../sqlite3.dll`.

## 2026-12-14 · T311 Reader header and chrome
- Did: `reader_header.dart` `ReaderHeader` (VISUAL_SPEC §5.5: 56 dp band + safe area in the theme's headerBand, optional
  headerRule, title `BkText.title` one line ellipsis, `A` and `×` with 48 dp hit areas, no fill). `ReaderBody` is now stateful:
  the view under an overlaid header that fades (`motionDuration(BkMotion.fast)`, instant under reduce motion) and ignores
  pointers when hidden; centre-third tap toggles; scrolling hides (from T309); `×` pops or goes home. Keys (Focus on the body):
  Esc hides the chrome, else closes; PageDown/Space, PageUp, arrows go through `ReaderNavigation` (implemented by the scroll
  view; the paged view will implement it too).
- Verified: `test/features/reader/reader_chrome_test.dart` (toggle + edges ignored, hide on scroll, × closes, Esc twice and
  PageDown); goldens `reader_header_ink.png` / `reader_header_paper.png` checked by eye against §5.5; verify.
- Decisions: `A` toggles the chrome for now; T312 makes it open the sheet (DESIGN §4.1: centre tap reveals header + sheet).
  Contents/search/go-to have no place in the spec's two-icon header: they go in a small row in the reader sheet (owner check).
- Next session should know: `ReaderHarness` now runs a GoRouter ('/' shows `home`).

## 2026-12-14 · T312 Reader sheet: themes and typography, persisted per book
- Did: `reader_sheet.dart` `ReaderSheet` (VISUAL_SPEC §5.6): row 1 sun/moon (toggles the user's light/dark theme) · font row
  (each name in its own font, selected scrolled into view) · size slider (7 steps 14–30, accent track + thumb, dim ticks, relays
  out on release only); row 2 line spacing 1.4/1.6/1.9 and margins 16/28/44 (segmented, 40 high, r12, text α0.12). Then the
  theme row (6 swatches; picking sets the light or dark slot), Scroll/Pages, and an actions slot (contents, search, go-to).
  PDFs show Fit width / Fit page instead of typography. `ReaderBody`: centre tap shows header + sheet (DESIGN §4.1), `A`
  hides/shows the sheet. Desktop: the reflowable text is a centred 680 pt column (`ReaderPrefsStyle.marginAt/userCssAt`; part
  of the signature and the user CSS).
- Verified: `reader_sheet_test.dart` (sheet toggling; font/line spacing/margins/theme relay out with the new CSS; mode switch
  doesn't relayout; prefs survive reopen; a new book gets the last used prefs; slider relays out once on release; PDF fit);
  goldens `reader_sheet_ink.png` / `reader_sheet_paper.png` checked by eye; `reader_style_test` column margins;
  `integration_test/open_book_test.dart -d windows`: OpenDyslexic 26/1.9 changes the signature and the page count, screenshots
  checked (Literata column centred; OpenDyslexic heading justified by the publisher CSS).
- Decisions (owner check): the sheet adds a theme row, the mode switch and a contents/search/go-to row below the spec's two rows —
  the spec's two-icon header leaves no other place for them. The integration test now uses a temp app-support dir (it was
  writing to the real database).
- Next session should know: F-RDR-03 waits for T317 to prove margins and theme on real pages too.

## 2026-12-14 · T313 Paged mode
- Did: `paged_reader_view.dart` `PagedReaderView`: one layout page per screen (reflowable: the whole viewport-sized page,
  uncropped; fixed: fit width (scrolls if taller) or fit page), turned by horizontal swipe, edge-third taps (now also in scroll
  mode: one screen), PageDown/Space/arrows; the turn is an `AnimatedSwitcher` fade (120 ms, instant under reduce motion); page ±1
  rendered offstage so their tiles are cached; pages without content are skipped (P&P's blank page 0). Each turn reports the
  page's first anchor and hides the chrome. `ReaderBody` picks the view from `prefs.mode`; `setPrefs` re-anchors on a mode change
  (no relayout).
- Verified: `paged_mode_test.dart` (scroll → paged → scroll keeps the anchor and the exact y, no relayout; swipe/edge/keys turn;
  blank pages 0 and 5 skipped; full uncropped pages + neighbours prefetched; mode kept per book); `open_book_test.dart -d windows`
  switches Alice to paged and turns a page (screenshots checked).
- Decisions: paged mode doesn't slide (DESIGN §6.7: fades only).
- Next session should know: OpenDyslexic renders with very wide letter spacing in MuPDF (looks like the font's design) — on the
  owner checklist.

## 2026-12-14 · T314 Fixed layout: dark themes keep images, fit width/page, zoom
- Did: dark themes request PDF tiles with `invertText` over the theme background (T309; the tile key carries both).
  `ScrollReaderView` for fixed layout: zoom 1–4× over the fit scale by pinch (two pointers, applied on release) or Ctrl+wheel
  (±25 %), tiles re-requested at the new scale, a horizontal scroll when wider than the view; zoom and fit changes keep the same
  point of the top page at the top (`_placeAt` re-places the list; the fit change measures with the old fit). Fit width/page is
  in the sheet (T312). Zoom is per open, not saved; paged mode uses fit only.
- Verified: `fixed_layout_test.dart` (Ink inverts, Paper doesn't; Ctrl+wheel → 1.25 × and tiles at 1.25, top kept; pinch → 2×;
  fit page halves a 1200 pt page and keeps the top); `integration_test/pdf_dark_theme_test.dart -d windows` on a generated PDF
  (black HELLO + red image): Ink → image (255,0,0), 2597 light text px, 0 black px, background (20,19,18); Paper → image red,
  2361 dark text px. F-RDR-06 → passes. F-RDR-02 → passes (T313 widget test + Windows switch).
- Decisions: Ctrl+wheel zooms without the pointer-signal resolver (the list registers first and would win).
- Next session should know: integration tests write their own temp app-support dir; the PDF is generated in the test (no new
  fixture).

## 2026-12-14 · T315 Table of contents
- Did: `toc_sheet.dart` `TocSheet` (reader theme surface, levels indented 16/level, current entry = last target ≤ position,
  bold + dot, list opens near it) shown modally by `showReaderSheet` (≤ 640 wide, ≤ 80 % tall); "Contents" in the reader
  sheet's action row; tap → `goTo(target)` + chrome hidden. `ReaderController.outline()` memoises the outline per open.
  libreader (`lr_find.c`, `lr_text.c`, no header change): `lr_outline_get` resolves every link first, then computes offsets
  grouped by chapter and page — one walk of each chapter's text before the last targeted page, and one extraction per targeted
  page for all its entries (sink "marks" record where each y would stop without stopping). Previously each entry re-extracted
  its chapter's (tall) reference page from the start. `lr_bench` prints `outline_ms`.
- Verified: P&P outline (63 entries) 2242 ms debug / 801 ms profile before → **295 ms profile** (Windows, `flutter drive
  --profile`), Release bench 765 → **207 ms**. New native test `outline_targets_headings_in_epubs` (P&P 63/63, Alice 16/16
  entries land on their heading); its printed targets are byte-identical between the old and new code (79 entries). Native
  suite 49/49. `toc_test.dart` (current entry; tap puts chapter 3 at the top); `integration_test/toc_test.dart` (P&P: entry 12
  "CHAPTER XII." → position == its anchor).
- Decisions: the outline is not prefetched at open (it holds the document mutex ~0.3 s and would delay the first tiles).
- Next session should know: `test_driver/integration_test.dart` exists for profile runs:
  `flutter drive --profile -d windows --driver=test_driver/integration_test.dart --target=integration_test/<file>.dart`.

## 2026-12-14 · T316 In-book search and go-to
- Did: `search_sheet.dart`: `SearchSheet` (query field, runs on submit, "N matches", each result shows ±40/60 units of
  chapter text with the match bold, tap pops the hit) and `GoToSheet` (percentage slider in the theme text colour, applies on
  release; fixed layout also takes a page number). `ReaderController.search / goToHit / goToPage / goToPercent / percentOf`.
  `hit_highlight.dart`: `HitHighlights` mixin used by both views paints the highlighted hit's glyph boxes (theme text α0.22,
  r2) over the tiles of its pages, boxes loaded per page from page text. Sheet actions: Contents · Search · Go to (own row);
  Ctrl+F / Ctrl+G.
- Verified: `search_test.dart` (hit jumps to the top, its 4 boxes painted at the right place in scroll and paged mode, not on
  other pages; "No matches"; Ctrl+F; go-to 50 % → page 6 of 12; PDF page number); sheet goldens regenerated and checked;
  `integration_test/toc_test.dart` (profile, Windows): P&P "Netherfield" 73 hits in 140 ms, a hit jumps (position == hit) and
  its boxes are painted; text at the hit == "netherfield". F-RDR-04 → passes.
- Decisions: a ligature ("fi" in Literata) draws two units as one glyph; the second has an empty box and is not painted.
- Next session should know: T317 adds emulator runs, reopen, the 30 s profile scroll and timings.

## 2026-12-14 · T317 Reader integration tests on Windows and the emulator, with timings
- Did: `integration_test/reader_test.dart` covers an EPUB and a PDF. Each opens through the picker, checks page text,
  search (+highlight), TOC jump, font/size/line spacing/margins/theme on real pages, paged ↔ scroll keeping the anchor, and
  a close that reopens from the recent books by stored path to the exact anchor with the same per-book settings.
  `scroll_perf_test.dart` (profile only) scrolls 30 s at 1000 px/s through P&P and a generated 60-page PDF; it fails on any
  frame > 32 ms (build or raster) or a tile cache over its cap. `support/books.dart`: fixtures on the desktop and generated
  books elsewhere. `--dart-define=BK_GENERATED=true` forces generated books; `--dart-define=BK_FIXTURES=<dir>` reads
  fixtures pushed to a device (`/data/local/tmp/bk_fixtures` on the emulator; it survives reinstalls).
  `page_geometry_test` uses the same books, so it runs on Android too.
- Fixes found by the tests:
  (1) Text started 2 em further in than the reader's margin because MuPDF's default stylesheet has
  `@page{margin:3em 2em}`. The user CSS now starts with `readerPageCss` (`@page { margin: 16pt 0 !important; }`). Text
  starts exactly at the margin, which the generated book proves with no publisher CSS.
  (2) Tile pixels are freed on a small `PixelFreer` isolate of their own (reader_ffi `tiles.dart`). A ~2 MB `free` on the UI
  isolate took 1.3 ms in debug; the helper isolate can't take it because it may be busy laying out for seconds. Live pixel
  counters are still zero at the end of the suite, and render_test now asserts no `lr_free_pixels` on the calling isolate.
  (3) Chapter starts are queued together (`Future.wait`) instead of one round trip at a time. The gain was not measurable.
- Verified: `flutter test integration_test -d windows` (13 pass, 2 skipped: profile-only scroll). On `-d emulator-5554`
  with P&P pushed, everything passes; with generated books too. Skipped there: 3 desktop-fixture tests reader_test covers,
  plus the profile-only scroll test. Profile Windows scroll: worst frame 3–22 ms, cache peak 149.9/150 MB (EPUB) and
  148.3/150 MB (PDF). Profile timings (P&P):
  - Windows: first open 730–780 ms; cached reopen 398–455 ms; PDF 190–205 ms.
  - Emulator: first open 1132 ms; cached reopen 501 ms; PDF 235–267 ms.

  These are in ADR 0009 Consequences. F-RDR-01, F-RDR-03, F-RDR-05 → passes (every F-RDR now passes).
- Decisions: integration tests use an 8 ms root-FFI debug budget (`relaxRootFfiBudget`). Under full-suite load,
  `lr_render_tile_async` (microsecond locks) measured 2 ms on the emulator and 1.016 ms on Windows. reader_ffi's host suites
  already relax the budget. Production stays at 1 ms.
- Not met: the 400 ms cached-open budget on P&P, missed by up to ~100 ms. ~160 ms of every open is `lr_doc_open` laying the
  book out at MuPDF's default size, then thrown away. `harness/proposals/317-open-without-default-layout.md` needs a FINAL
  `libreader.h` comment change, so it waits for the owner. Emulator profile scroll on P&P fails the 32 ms bound (raster p50
  16 ms, a 395 ms spike); the emulator draws through a GLES translator, so the S25+ is the real check.
- Next session should know: profile runs that end inside the reader must close it first (`closeReader`). Otherwise the
  dispose-time position save races the database closing at teardown.

## 2026-12-14 · T318 Delete the dev engine probe
- Did: deleted app/lib/dev/ (engine_probe, engine_probe_screen), its route and the Home "Engine probe (dev)" link,
  app/assets/dev_fixtures/ (copies of fixtures/alice-in-wonderland.epub and text-outline.pdf, byte-identical; the
  repo fixtures stay) with its pubspec entry, app/test/dev/, and integration_test/engine_probe_test.dart.
  `reader_theme_css_test` used the probe's fixture locator; it now takes its EPUB from `support/books.dart` (P&P on the
  desktop, the generated book on Android), so it runs on the emulator as well.
- Verified: `flutter analyze` clean; no reference to the probe in app/ (only historical notes in prompts.md and an applied
  proposal). `verify.sh --full` failed only on the two shell goldens, whose isolated diff is exactly the removed link; they
  were regenerated, and `flutter test` (73) passes. reader_theme_css_test passes on Windows and emulator-5554. The full
  gate runs again in T399.

## 2026-12-14 · T399 M3 gate (waiting for the owner)
- Gate:
  - `bash scripts/verify.sh --full`: OK in 348 s (app 73, packages, native 49/49, Windows integration 11 + 2 profile-only
    skips).
  - `flutter build windows` (Release): OK.
  - `flutter build apk --debug`: OK.
  - `flutter test integration_test -d emulator-5554`: OK in 202 s. 8 pass. 5 skipped: 3 desktop-fixture tests that
    reader_test covers on Android, and the 2 profile-only scroll tests.
- Slow or flaky:
  - P&P cached open misses the 400 ms budget (proposal 317).
  - Debug first open of P&P takes 3–5 s on Windows (profile: 0.75 s).
  - The root-FFI 1 ms debug budget was hit by scheduler jitter under full-suite load, so integration tests use 8 ms.
  - The emulator's profile scroll fails the 32 ms bound on P&P (GLES translation).
- Bookkeeping: T309's status was left `todo` at its commit although all its tasks were done; set to `done`.
- Owner items: harness/reviews/OWNER_TODO.md "From M3".

## 2026-12-14 · M3 accepted
- The owner read a real book and accepted M3 ("everything works perfectly").
- Gate (T399): `verify.sh --full` OK, `flutter build windows` OK, `flutter build apk --debug` OK,
  `flutter test integration_test -d emulator-5554` OK.
- All F-RDR-01..06 pass.
- Still open in OWNER_TODO "From M3", none blocking Phase 4:
  - proposal 317 (open without the default layout);
  - the reader sheet's extra rows;
  - OpenDyslexic spacing;
  - F-ENG-05 on the S25+;
  - push `main`.
- Next: Phase 4 (Library).

## 2026-12-14 · Owner defaults after M3
- The owner took the defaults for the open OWNER_TODO items:
  - Proposal 317 is APPROVED. The Phase 4 kickoff writes its ticket, which may edit the `libreader.h` comment. Covers must
    then lay the document out on demand.
  - The reader sheet keeps its extra rows (themes, Scroll/Pages, Contents · Search · Go to).
  - OpenDyslexic spacing is unchanged.
  - Windows gets no splash.
  - Proposal 109 stays applied.
  - The probe-era M0/M1 look-at-a-book items are superseded by the M3 read.
- Still open: F-ENG-05 on the S25+ (needs the device), and pushing `main`.
- Phase 4 kickoff should know: write the proposal-317 ticket first; it touches the open path that library import uses.

## 2026-12-14 · Phase 4 kickoff
- Specs finalised: docs/modules/indexer.md and library.md (FINAL), domain.md/data.md Phase 4 additions, ADR 0012 (covers
  are JPEG ≤ 400×600, not WebP: Flutter cannot encode WebP on Windows; `books.coverPath` is a file name, never a path).
  Tickets 401–415 and milestone 499 written; every F-LIB feature is covered.
- Owner instruction for this phase: run on without stopping after each ticket; stop only for a major decision. The
  spec-freeze OK was therefore taken as given; the interfaces are in the specs for the owner to read at M4.
- Decisions: Android folders are mirrored by a small Kotlin `SafMirror` (no plugin dependency) into
  `<appSupport>/saf/<rootId>/` and indexed like a desktop folder; books open from the mirror. "Remove from this device"
  per book is left to Phase 8 (it needs the cloud copy); removing a root only drops its rows.

## 2026-12-14 · T401 Open reflowable books without a default layout (proposal 317)
- Did: `lr_doc_open` no longer lays a reflowable book out (page_count and chapter_count are 0, has_text_layer reports 1
  until the first layout). `lr_render_cover`, chapter text, search and outline lay it out on demand at 400×600 pt,
  12 pt (`lr_doc_ensure_layout`); page-mapping calls return LR_E_RANGE until `lr_layout`. libreader.h: comments only.
- Verified: `verify.sh --native` 51/51 (new: open_does_not_layout_reflowable, on_demand_layout_serves_cover_text_search_outline;
  eight older tests now lay the document out first); reader_ffi tests and app tests green. The P&P cached-open timing is
  measured in T415 (Windows and emulator integration timings).
- Next session should know: anything reading `doc.info.pageCount`/`chapterCount` must do so after `layout`.

## 2026-12-14 · T402 Domain: library types, shelf titles, Book fields
- Did: `Book` gained shelfPath, coverPath, dominantColor, hasTextLayer (optional); WatchedRoot, RootKind, BookPresence,
  ShelfKey, ShelfCount, LibraryEntry, IndexedFile, IndexedBook, Collection, Tag, `shelfTitles`, `compareShelfTitles`.
- Verified: domain tests (new library_test.dart incl. a uniqueness property over two roots), analyze clean.

## 2026-12-14 · T403 Data: schema v2, library repo, collections and tags
- Did: schema v2 (`watched_roots`; `book_files.rootId`, `mtimeMs`) with a real `onUpgrade` and a generated schema_v2
  dump/test; `LibraryRepo` (roots, filesOfRoot, fileByHash, upsertIndexed, markGone, touchFile, watchEntries, watchShelves),
  `CollectionsRepo`, `TagsRepo` (tombstone deletes, case-insensitive tag names, links come back when re-added).
- Verified: data tests 25/25 (v1 → v2 migration keeps rows; moves keep ids; streams re-emit); analyze clean.
- Decisions: added `fileByHash` to the spec (duplicate detection across roots). `shelves` table stays empty; shelves are
  a query. `books.coverPath` stores a file name.

## 2026-12-14 · T404 Indexer: scan a folder for supported files
- Did: indexer is now a Flutter package (domain, data, reader_ffi). `scanFolder` (isolate) returns a `FolderScan` (files with
  shelf paths, mtime, size, plus errors); models IndexerConfig, FoundFile, ScanError, ScanReport, IndexEvent.
- Verified: indexer tests 6/6, analyze clean. Spec: `scanFolder` returns `FolderScan` (not a bare list) so errors travel with it.

## 2026-12-14 · T405 Indexer: probe a book (hash, metadata, cover, dominant colour)
- Did: `hashFile`, `probeBook` (open → lay a reflowable book out at 400×600 so page/text-layer facts are real → cover
  400×600 → JPEG file `<hash>.jpg` written on an isolate), `dominantColorOf` (median cut to 16 colours, skips
  near-black/near-white), `encodeCoverJpeg`, typed `ProbeFailure` (corrupt, password, unsupported, unreadable).
- Dependency added: `image` (brendan-duncan/image, publisher taosengine.com, v4.x, the de-facto pure-Dart encoder; vetted on
  pub.dev). `watcher` (dart.dev tools) comes with T406.
- Verified: indexer tests 17 (7 fixtures incl. EPUB/MOBI/FB2/PDF/CBZ with real covers, corrupt + password failures,
  colour cases); analyze clean. The first run builds libreader for the host (~30 s) into packages/indexer/build.

## 2026-12-14 · T406 Indexer: LibraryIndexer with parallel probing and identity-preserving moves
- Did: `LibraryIndexer.start/scan/scanAll/watch/unwatch/dispose/events`. A scan walks (isolate), skips files whose
  path+size+mtime match their row, hashes the rest (isolate) and only opens new hashes (N engines, each with its own helper
  isolate; started lazily); a known hash with a cover is a move (`touchFile`, no open). Missing files → `presence cloud`;
  copies of one book → `duplicates`; probe failures → `errors`, the book is not marked gone. Desktop watcher (`watcher`,
  dart.dev tools publisher, vetted) with a debounce; `watch` completes when the watcher is ready.
- Verified: 10 tests with the real engine and an in-memory database: nested shelves + covers, unchanged rescan opens
  nothing, move/rename keeps id + progress with no open, delete → cloud → restore → local, duplicates, corrupt/password files,
  serialised scans + events, engine count/dispose, scanAll with a missing root, watch → rescan.
- Decisions: several engines in one isolate instead of engines in worker isolates: libreader's lr_shutdown is process-wide,
  and a second isolate disposing its engine would shut libreader down under the first. Each engine has its own helper
  isolate, so MuPDF work is parallel and off the UI isolate.

## 2026-12-14 · T407 Indexer budget: 1,000 generated books in under 60 s
- Did: test support writes 700 tiny valid EPUBs (own stored-zip writer) and 300 one-page PDFs over 30 nested folders
  into a temp dir (deleted afterwards, never committed). `budget_test.dart` indexes them and rescans.
- Verified: first scan **11.2 s** for 1,000 books (budget 60 s; flutter test = JIT, default 4 probe engines), 1,000 distinct ids,
  1,000 cover files; unchanged rescan **108 ms** (budget 5 s). F-LIB-02 flipped to passes (budget + move-keeps-identity tests).

## 2026-12-14 · T408 Library providers, Add folder and rescan on Windows
- Did: `app/lib/features/library/`: `FolderSource` (+ `DesktopFolderSource`: directory picker, one root per folder whatever the
  slashes), providers (roots, entries, shelf counts, collections, tags, `shelvesProvider` with disambiguated titles, filter
  notifier, scan status, `libraryIndexerProvider`, `libraryStartupProvider` read by the shell: scans every root in the
  background and watches plain folders), `LibraryActions` (addFolder, rescanAll, removeRoot). `appTestOverrides` stubs the startup.
  Data: `ensureOpened` leaves a root book's file where its root has it (opening a picked copy no longer moves it).
- Verified: app tests 82 (8 new: folder source, shelves, filter, addFolder/startup/remove with fake indexer and source,
  scan status); data tests 26; analyze clean. No IO on the UI isolate: the scan, hashing and DB all run elsewhere.
- Next session should know: Riverpod 3 pauses unlistened providers: tests that await `.future` of a derived provider must
  `container.listen` it first. The "+" menu itself comes with the grid (T410); Android's `FolderSource` with T409.

## 2026-12-14 · T409 Android: SAF folder grant and the app-private mirror
- Did: Kotlin `SafMirror` (DocumentsContract walk, copies supported files into `<support>/saf/<stamp>/` keeping the layout,
  skips unchanged size+mtime, deletes what left the tree) and channel `boooookkkss/saf` in MainActivity (`pickTree` with a
  persistable read grant, `sync` on a background thread, `hasGrant`, `release`); no new dependency. Dart `AndroidFolderSource`
  (one root per tree URI, sync only while the grant lasts, release deletes the mirror on an isolate) chosen by
  `folderSourceProvider` on Android; `ResumeRescan` rescans on resume (≥ 30 s apart).
- Verified: app tests 89 incl. fake-channel tests for pick/sync/revoked/release and the resume rule; `flutter build apk --debug`
  compiles the Kotlin. NOT yet run against the real system picker: the `+` menu that starts it arrives in T410, so the
  emulator check moved to T415.
- Decisions: books open from the mirror path (`book_files.localPath`), so the reader never sees a SAF stream.

## 2026-12-14 · T410 Library grid: sections, covers, ribbon, shelves in the sidebar
- Did: `LibraryScreen` replaces the placeholder: top bar (logo on phone / LIBRARY on desktop) with a `…` / `+` pill (Rescan,
  Folders… sheet to remove a root, Settings; Add folder), scan status line, filter chip, Currently Reading first, one section per
  shelf (titles from `shelfTitles`), "Opened files" last; SliverGrid per section, 2 columns on phones, ≥ 2 by width on desktop.
  `LibraryCover` (cover file via `coverImageProvider`, ribbon and % from `CoverCard`, cloud-only books dimmed with a cloud and a
  "Not on this device" snack on tap), empty state "NO BOOKS YET" + Add books. Windows sidebar lists the shelves
  (`SideNavShelf`); tapping one filters, tapping again clears. `buildSections` is pure and unit-tested.
- Verified: app tests 104 pass incl. goldens `library_phone`, `library_desktop`, `library_empty`; `verify.sh` OK.
  F-LIB-03 flipped. F-LIB-01 waits for T415 (SAF on the emulator).
- Notes: `LibraryActions` is no longer `final` so tests can subclass it; `appTestOverrides` now stubs the library streams so the
  sidebar stays off the database; the phone shell test checks the `+` button instead of a Library title.

## 2026-12-14 · T411 Pull-out interaction
- Did: `PullOutCover` (app/lib/features/library/pull_out_cover.dart): MouseRegion hover timer (1.3 s, leave cancels and resets),
  raw `Listener` for touch (hold 1.3 s lifts + `HapticFeedback.lightImpact`, release in place cancels, drag > 16 dp after the pull
  opens once, a move > 8 dp before the pull is a scroll and cancels, a short tap or a click opens, pointer cancel cancels, right click
  calls `onMenu`, timers cancelled on dispose). It never claims the gesture arena, so the grid scrolls normally. Wired into
  `LibraryCover` (`CoverCard.lifted`; the card's own reduce-motion handling makes the lift instant).
- Verified: 11 PullOutCover tests (fake time, TestGesture, mocked haptic channel) + a grid test (hold lifts, scrolling over a cover
  does not); app tests pass. F-LIB-04 flipped. The "looked at on Windows" step is on the M4 owner checklist (hover a cover 1.3 s).
- Notes: tap/click still opens the reader until T412 adds the detail route; T412 rewires `onOpen`.

## 2026-12-14 · T412 Book detail screen
- Did: `BookDetailScreen` at `/book/:bookId` (full screen above the shell): hero gradient from `dominantColor` (tealDeep fallback) to
  ink, centred cover (148 × 222; 180 × 270 and a 640 column on desktop), title / author caps, 64 dp Continue straddling the
  sheet (→ `openReader`), PROGRESS block (`N %`, `GradientProgressBar`, "Not started" / "N % read · Reading time appears after
  your first sessions"), WHERE YOU LEFT OFF "No recap yet", ornament dividers, disabled Notes / Highlights / Vocab rows. A
  cloud-only book shows a "Not on this device" chip instead of Continue. No page count anywhere. A missing book shows a message
  and Back. The grid tap now opens the detail (`openBookDetail`); Hero tag `cover:<bookId>` is carried by the opened grid cover
  only (`openingCoverProvider`: a book in progress shows twice), with a shuttle that flies the detail's picture.
  `bookEntryProvider` picks one entry out of `libraryEntriesProvider`.
- Verified: 10 detail tests (content, not started, Continue → reader, cloud, back, missing book, grid → detail → back) + goldens
  `detail_phone`, `detail_fallback`, `detail_desktop`; app tests 126 pass. F-LIB-05 flipped.
- Notes: the detail's `…` menu (tags and collections) arrives with T413. `docs/modules/library.md` updated (cloud tap, `bookEntryProvider`).

## 2026-12-14 · T413 Collections and tags in the UI
- Did: `OrganiseActions` (+ `DbOrganiseActions`) and `organise.dart`: one sheet per book (toggle row per collection, chip per tag,
  fields to create either, which also attach) opened from the detail `…` button, a right click on a grid cover, and a touch pull
  released in place (the long press; `PullOutCover` now calls `onMenu` there). Filter chips under the Library top bar (collections
  then tags; one at a time, the chosen chip clears; the shelf filter chip first). Library `…` → Collections… sheet renames and
  deletes (tombstones); deleting the filtered collection clears the filter.
- Verified: 6 organise widget tests with an in-memory fake (create collection → add two books → remove one → filter; tag + filter; a
  collection replaces a tag filter; detail menu; touch long press; rename/delete) + a real-DB test of `DbOrganiseActions`; app tests
  132 pass. F-LIB-06 flipped.
- Deviation: the ticket said the filter is part of the route query; it stays in `libraryFilterProvider` (documented in
  `docs/modules/library.md`), because the sidebar shelf rows and the chips already drive that provider and no deep link needs it.

## 2026-12-14 · T414 Home and the pill show covers; opened files join the library
- Did: Home's recent books are now a horizontal row of covers (112 wide, 2:3; the tile with title and author when there is no cover),
  under a RECENT heading; "Open a book…" and the `home.openBook` / `home.recent.<id>` keys are unchanged. `ContinueReading` carries
  `coverPath` and the shell hands the pill the cover image. Picker-opened books (rootId null) already reach the grid through
  `libraryEntriesProvider` and show in Currently Reading and "Opened files" (T410 `buildSections` tests).
- Verified: Home tests updated (not deleted) + one new test for covers on Home and the pill; app tests pass.
- Notes: picker-opened books have no generated cover yet (the opener does not probe), so they show the tile. A recent's tap still opens
  the reader (resume), the grid's tap opens the detail.

## 2026-12-14 · T415 Library integration tests on Windows and the emulator
- Did: `app/integration_test/library_test.dart` (+ `support/library_gen.dart`, a copy of the indexer's test generator): 30 generated
  books (20 EPUB, 10 PDF) in 30 nested folders → Add books (the picker is faked with `DesktopFolderSource(pickDirectory:)`, so the
  same test runs on both platforms) → scan → every book has a cover file → 30 shelves with unique titles → a cover opens the detail →
  Continue reaches the reader → back → pull-out (Windows: mouse hover 1.0 s no lift, 1.5 s lifted, leaving lowers; Android: hold,
  lift, release shows the book menu) → a file moved to another folder: same id, same hash, progress 0.5 kept, shelf changed, 30 books.
- Verified (both green): `flutter test integration_test/library_test.dart -d windows` and `-d emulator-5554`.
  Timings (debug builds): Windows first paint 791–882 ms, scan of 30 books 1.6–1.8 s, rescan after a move 117–172 ms;
  emulator first paint 1068 ms, scan of 30 books 2.3 s, rescan after a move 140 ms.
- SAF on the emulator, by hand with adb + uiautomator (the system tree picker is not drivable from integration_test): pushed
  2 EPUBs + 1 PDF into `/sdcard/Download/BKBooks/{Fiction,Docs}`, tapped Add books → Download → BKBooks → Use this folder → Allow:
  the tree was mirrored into `files/saf/<id>/…` (same layout), the shelves FICTION (2) and DOCS (1) appeared with real covers,
  a cover opened the detail, Continue opened P&P from the mirror, and after a force-stop and relaunch the library was still
  there with no new grant. This found a real bug: the **upper half of the 64 dp Continue button was not tappable** (it hung out
  of its Stack's bounds, so a touch at the sheet's top edge missed; `tester.tap` hit exactly the boundary and passed). Fixed
  (the button now sits inside the Stack's bounds) with a widget test that taps its upper half; goldens unchanged.
- Cached-open timings, profile builds (`flutter drive --profile`), P&P: **Windows cached reopen 279 ms** (was 398–455 ms), first
  open 532 ms, PDF 199 ms; **emulator cached reopen 100 ms** (was 501 ms), first open 401 ms, PDF 217 ms. Proposal 317 paid
  off: both are under the 400 ms budget. (The same test in a debug build shows 1.6 s on Windows: debug only.)
- Real books: a throw-away probe of the 6 files in "Interesting Stuff" (not committed, not in the repo) gave title, author, cover
  and colour for all of them in 56–252 ms each, including the MOBI-free EPUB/PDF copies of Man's Search for Meaning; the
  Game Theory PDF has no title metadata, so its title is the file name.
- Flips: F-LIB-01 (shelves flat at any depth; SAF persisted grant on the emulator). F-LIB-02..06 were flipped by T407–T413.

## 2026-12-14 · M4 gate (waiting for the owner's acceptance)
- `bash scripts/verify.sh --full` OK (all unit tests, native 51/51, Windows integration incl. `library_test`); `flutter build windows`
  (Release) OK; `flutter build apk --debug` OK; `flutter test integration_test -d emulator-5554` (BK_FIXTURES pushed): 9 pass, 5 skipped
  (desktop-only), 0 fail. Emulator timings: library first paint 1.6 s, scan of 30 books 4.0 s (debug build, emulator under load),
  rescan after a move 181 ms, P&P cached reopen 173 ms (debug) / 100 ms (profile).
- Nothing flaky seen. Slow: the full gate takes ~15 min on this laptop (Windows debug builds of each integration file).
- Owner checklist posted in the chat and in `harness/reviews/OWNER_TODO.md` ("From M4"). Not accepted yet: M4 stays open.

## 2026-12-14 · M4 accepted
- The owner tested Phase 4 on Windows and on the phone and accepted M4. Layout decisions kept as they are: no "LIBRARY" title on the
  phone Library top bar (logo tile and the `…` / `+` pill), and no title text on a cover that has a picture.
- Gate results: `verify.sh --full` OK; `flutter build windows` OK; `flutter build apk --debug` OK; emulator integration suite 9 pass,
  5 skipped (desktop-only), 0 fail. Features F-LIB-01..06 all `passes: true`. No review at M4 (only M5 and M10).
- Still open for the owner: F-ENG-05's last step (page 1 of an EPUB and a PDF on the S25+, say so and it is flipped) and pushing `main`.
- Next: Phase 5 (Annotations + project review #1) in a new chat; no Phase 5 tickets exist yet (its kickoff writes 501..599).

## 2026-12-15 · F-ENG-05 passes
- The owner confirmed on the S25+ that an EPUB and a PDF both open on page 1 (the last step of F-ENG-05). `passes` flipped to true.

## 2026-12-15 · T501 Domain: annotation types, range context and re-anchoring
- Did: `packages/domain/lib/src/annotation.dart`: `AnnotationKind`, `HighlightColor`, `Annotation` (covers, touchesChapter,
  isPoint, copyWith), `rangeWithContext` (quote capped at 1,000 units; bookmark quote = 64 units after the point; 32-unit
  prefix/suffix; never splits a surrogate pair), `quoteMatches` (whitespace-insensitive), `reanchor`, `isTextSpace`
  (same set as `lr_text_is_space`).
- `reanchor`: whitespace-squeezed exact search; candidates scored by prefix/suffix agreement minus distance from the old
  offset; edge whitespace of the quote given back; a range whose quote was capped keeps its old length.
- Verified: `dart test` in packages/domain (97, incl. a 300-case property test: random text, edits before the range).
- Decisions: the spec gained `touchesChapter` (used by the repo/reader to load ranges crossing a chapter).
- Next session should know: re-anchoring is exact (no fuzzy match); a quote edited by the publisher is "orphaned".

## 2026-12-15 · T502 Data: AnnotationsRepo
- Did: `AnnotationsRepo` (repos.dart) + `DriftAnnotationsRepo` (annotations_impl.dart) over the v1 `annotations` table, no
  migration: add (UUIDv7), update, delete (tombstone), `watchChapter` (start.chapter <= c <= end.chapter, by start),
  `watchBook` (by start, then createdAt), `changes` (broadcast of book ids). Every write → OpSink. `SettingsKeys`
  gained `annotationsExportFolder` and `annotationsAutoSync`.
- Verified: 6 new in-memory repo tests; data package 32 pass; `verify.sh --changed` OK.
- Decisions: `updatedAt` is kept in `hlc` as a ms string (strictly increasing per repo) until Phase 8 replaces it.
- Next session should know: `AppDatabase.close()` also closes the `changes` controller.

## 2026-12-15 · T503 One-chapter fixture and chapter-text cache measurement
- Did: `tool/make_fixtures.py one-chapter` → `fixtures/one-chapter.epub` (P&P's 17 spine items joined into one XHTML; no
  images/ids/links; 286 KB; SHA-256 + expected.json entry; `check` OK). `lr_bench textcache <book>` measures the chapter-text
  build, bytes per cached chapter, and the first/next `pageText` after layouts at 12/20/28 pt.
- Measured (Windows Release, one-chapter.epub, 400×700 pt): layout 113 ms (697 pages); chapter text 733,191 units, build
  312 ms, ≤ 4.4 MB cached; first pageText after a layout (the counting pass, doc mutex held) 202 ms @16, 194 @12,
  214 @20, 263 @28; next page 0.3–0.7 ms; relayout 68–70 ms. Peak working set 98.7 MB during the build (transient).
- Verified: `verify.sh --native` 51/51; reader_ffi tests 65 pass with the new fixture present.
- Decisions: none taken: the MB cap is the owner's (OWNER_TODO "From M5", recommendation 24 MB + keep the count cap);
  T516 is blocked on it.
- Next session should know: the ~0.2 s counting pass happens on the first pageText after each relayout of a one-chapter
  book; highlights/selection reuse the page text the views already fetch, so they add nothing to it.

## 2026-12-15 · T504 Reader: highlights painted from annotations
- Did: design_system `ReaderHighlights` (ids, `swatch`, `fill`, `blendMode`: multiply on light themes, 30 % tint on dark).
  `PageTextCache` (LRU 48 pages, failed fetches dropped) on `ReaderLayout.text`, now used by search-hit boxes too.
  `features/annotations/`: `chapterAnnotationsProvider`/`bookAnnotationsProvider`, `lineRects` (glyph boxes → one rect per
  run on a line), `AnnotatedPage` + `AnnotationPainter` (fills, note marker after the last rect), wrapped around the tiles
  in both views (reflowable and fixed).
- Verified: design_system palette tests; 3 lineRects tests; 3 widget tests (scroll + paged, delete, note marker, a range
  crossing chapters on both pages, PDF scale); app 140 pass; `verify.sh --changed` OK.
- Decisions: the palette is a design_system addition (listed in OWNER_TODO for review).
- Next session should know: `AnnotatedPage` only fetches page text when its chapter has annotations; selection (505)
  should reuse `layout.text`.

## 2026-12-15 · T505 Reader: text selection
- Did: `features/annotations/selection.dart`: `ReaderSelection` (+ `readerSelectionProvider` per book), pure `nearestGlyph`,
  `caretAt` (before/after the nearest glyph by its centre), `wordAt` (run of letters/digits/marks/apostrophes/hyphens in
  one chapter), and `PageRegistry` (pages on screen: page under a global point, caret/word/annotation at a point, global
  glyph boxes of a range). `AnnotatedPage` registers itself, paints the selection (theme text α0.2) and loads its page
  text only on demand (pointer down, or annotations/selection in its chapter). `selection_layer.dart`:
  `SelectionGestures` (mouse pan with DragStartBehavior.down; touch/stylus long press → word, drag extends) and
  `SelectionHandles` (touch only; follow scrolling via a tick from ScrollNotifications). ReaderBody: a tap clears the
  selection instead of toggling chrome/turning; shift-click extends; Escape clears. Paged mode: the mouse no longer
  turns pages by horizontal drag (selection), and only the page on screen registers (not the offstage neighbours).
- Verified: 6 selection tests (pure caret/word; mouse drag down and up; shift-click; Escape; tap clears; long press word +
  end handle drag; paged mode) + all reader tests; app 145 pass; `verify.sh --changed` OK.
- Decisions: page text is not fetched eagerly for every built page (a cached reopen would pay the per-layout counting
  pass, ~0.2 s on a one-chapter book, before the first selection).
- Next session should know: no auto-scroll at the screen edge while dragging (out of scope); the by-hand Windows check is
  covered by T515's integration test with the real engine.

## 2026-12-15 · T506 Reader: selection toolbar, highlight with a colour, copy, edit and delete
- Did: `annotation_actions.dart`: `captureRange` (quote/prefix/suffix from a WINDOW of chapter text via
  `chapterTextRange`, never the whole chapter; cross-chapter ranges take the suffix from the end chapter), `rangeText`,
  `AnnotationActions` (highlight, recolor, setNote, delete, bookmark). `selection_toolbar.dart`: `SelectionToolbar`
  (theme surface, 1 dp border, five dots, Note, Copy, Delete for an existing one; a Wrap capped at the view width, above
  the selection or below it past the handles; follows scrolling). ReaderBody: tapping a highlight selects it (with its id)
  instead of toggling chrome/turning; Ctrl+C copies the selection.
- Verified: 3 toolbar tests (select → blue → stored with quote "world", prefix "hello ", 32-unit suffix, painted; tap →
  green (same id) → delete; Copy → clipboard "hello world"); `verify.sh --changed` OK.
- Decisions: the toolbar wraps to two rows on narrow screens (one row overflowed 400 dp with Delete).
- Next session should know: the Note button is wired in T507 (`_editNote` in reader_screen.dart).

## 2026-12-15 · T507 Reader: notes
- Did: `note_sheet.dart` (`NoteSheet`: the quote with a dim bar, a 3–8 line field, Cancel/Save; Save pops the text, an
  empty string clears). ReaderBody `_editNote`: on a selection → a yellow `note`; on an existing highlight → `setNote`
  (blank → back to a highlight). The toolbar shows an existing note's text above its buttons and says "Edit note".
- Verified: notes widget test (add → stored as note with quote "world" + marker → reopen on the same DB → still painted →
  edit → clear → plain highlight → Cancel changes nothing); `verify.sh --changed` OK.
- Also: commit b79f470 fixed T506's shift-click test (the toolbar, now under a selection near the top, took the click).
  T506 had been committed with that test red; from here on the close-out checks verify's exit status.
- Next session should know: F-ANN-01 ("both survive reopen") is covered by widget tests; flipped after T515's
  integration test on the real engine.

## 2026-12-15 · T508 Anchors survive relayout: verification, re-anchoring and the relayout matrix
- Did: `packages/reader_ffi/test/relayout_anchor_test.dart` (real engine): three 60-unit ranges at 10/50/90 % of a chapter
  must be spelled exactly by the glyphs of their pages in 4 layouts (12 pt/16 margin/Ink, 18/44/Paper, 26/16/Paper,
  26/44/Ink; CSS of toUserCss's shape) on P&P chapter 8, `one-chapter.epub` and `text-outline.pdf`; the quotes stay the
  same. App: `annotation_verifier.dart`: `AnnotationVerifier.ensure(chapter, annotations)` runs once per chapter per open
  (from `AnnotatedPage`): compares each quote with the text at its offsets (one windowed `chapterTextRange` each); a
  mismatch → `reanchor` in the chapter, then ±1 → written back; not found → `orphanedAnnotationsProvider` (kept unchanged).
- Verified: engine matrix 3/3 (3 s, Release lib); verifier unit test; widget test (moved "world" 0..5 → 6..11, "zebra"
  orphaned and unchanged, a correct one not rewritten); `verify.sh --changed` OK.
- Decisions: orphaned is per open (no column); the lists show it (T510).
- Next session should know: seeding several annotations inside ONE `tester.runAsync` hung the widget test for good
  (drift's stream updates vs the fake zone); seed one write per `runAsync`. Use `--timeout` / `timeout` when running a new
  widget test. F-ANN-02 is flipped after T515 (the app-level check on the real engine).

## 2026-12-15 · T509 Bookmarks
- Did: the reader sheet's action row starts with **Bookmark** / **Remove bookmark** (key `sheet.bookmark`) and Ctrl+D
  toggles too: a bookmark is a point at the position (top of the screen) with a 64-unit quote; "on this page" = its
  anchor's page in the current layout equals the position's (`PageGeometry.locate`). `AnnotatedPage` shows a dimmed
  `Icons.bookmark` (theme text, 20 dp) at the top-right of a page holding one (`bookmark-mark-<page>`).
- Fixes found by the tests: `captureRange` cut a bookmark's quote to the context window (33 units); the sheet's action
  row (now 4 actions) overflowed 400 dp: it is a `Wrap` (spaceAround) that wraps on narrow screens.
- Verified: 2 bookmark tests (sheet add → stored point (1,100) + mark on page 5 only + label flips → remove; Ctrl+D twice);
  reader + annotation tests 75 pass; `verify.sh --changed` OK.

## 2026-12-15 · T510 Notes & highlights sheet: lists that jump
- Did: `annotations_sheet.dart` (`AnnotationsSheet`: chips All · Highlights · Notes · Bookmarks; rows in reading order with
  a 3 dp bar in the highlight colour (bookmarks dim), the quote, the note in italics, "Bookmark · <location> · text not
  found"; empty state; an optional `footer` for export), `location.dart` (`locationLabel`: last outline entry at or before
  the anchor; PDFs add "p. N"; no outline → "Part N"), `chromeSheetTheme` (the chrome tokens as a ReaderTheme for sheets
  outside the reader). Reader sheet action **Notes** → the sheet → `goTo(range.start)`. Book detail: **Notes ›** and
  **Highlights ›** are live (`showBookAnnotations`, outline via `bookOutlineProvider`, which opens the book briefly); a pick
  sets `readerStartProvider(bookId)` (read once by `ReaderController.build` instead of the saved position) and opens the
  reader.
- Verified: location tests; sheet tests (rows, order, labels, chips, tap jumps to (1,230); empty state); detail test
  (Highlights → sheet with the outline label → pick → reader with the start override); goldens regenerated (only the
  two labels changed, checked on the isolated diff); `verify.sh --changed` OK.
- Decisions: the start override replaces the saved position for that open (like a TOC jump; scrolling saves it).
- Next session should know: chips scroll horizontally on narrow screens (tests use `ensureVisible`).

## 2026-12-15 · T511 Markdown rendering (packages/annotations)
- Did: new pure-Dart workspace package `packages/annotations` (deps: `domain` only; no third-party dependency added).
  `renderMarkdown`: YAML frontmatter (title, author, tags, book_id, format, `added:` when known, exported, counts; strings
  double-quoted and escaped), `# title`, `*author*`, "## Highlights and notes" with a `### <location>` heading whenever the
  location changes, each quote as `>` paragraphs (Markdown block starts escaped), the note, then `*colour · note · date*`;
  "## Bookmarks" as a list; empty book → "_No highlights yet._". `displayQuote` drops a ' ' between two Han/Kana/CJK
  punctuation characters (Phase 5 note 4); Thai, Korean, Latin keep theirs. `exportFileName`: strips `<>:"/\|?*#^[]` and
  control characters, trailing dots/spaces, reserved device names (→ `CON_`), 120-character cap, "Untitled"; a taken
  name (case-insensitive) adds " - author", then " (first 8 of id)".
- Proposal for the owner: `harness/proposals/511-zwsp-separator.md` (chapter text would keep U+200B as its own separator,
  so Thai exports lose their stray spaces; not blocking).
- Verified: 7 snapshot/unit tests (`dart test` in packages/annotations); `verify.sh --changed` OK.
- Decisions: frontmatter also has `format` (useful for Obsidian queries; the spec lists the minimum).

## 2026-12-15 · T512 Manual Markdown export (Windows) and the export folder
- Did: `export_target.dart`:
  - `ExportTarget` (label, write); `DirectoryExportTarget` writes `<name>.tmp` then renames it, inside `Isolate.run`.
  - `ExportFolder` (current, pick); `DesktopExportFolder` uses `file_selector.getDirectoryPath` and stores the path in
    `annotations.exportFolder`.
- Did: `exporter.dart`, `AnnotationExporter`:
  - `exportBook` and `exportAll` (the second skips books with no annotations).
  - File names are given in library order (addedAt, then id), so a book's name stays the same.
  - Tags come from the library entries; markdown is rendered in `Isolate.run`.
- Did: providers (`annotation_providers.dart`):
  - `outlineLoaderProvider` opens each book once and caches its outline; a failure is not cached.
    `bookOutlineProvider` uses it.
  - Also new: `exportFolderProvider`, `annotationExporterProvider`.
- Did: UI:
  - `ExportFooter` in both Notes sheets (reader and book detail): **Export…**, the folder label, **Change folder**, and a
    one-time status line ("Exported Emma.md" / "Export failed: …").
  - Library › More › **Export notes…** exports every annotated book; a snack bar gives the count.
- Did: `ReaderHarness.pump` takes `overrides`. No new dependency (`file_selector` was already in app; `annotations` is
  the workspace package).
- Verified:
  - exporter unit tests (temp folder): frontmatter, quote, note, location; a re-export replaces the file and leaves no
    `.tmp`; export-all writes 2 of 3 books with the author suffix; the folder is remembered.
  - Widget tests: the reader sheet exports into a temp folder, and the picker is asked only once; Library's Export
    notes… writes and reports.
  - `verify.sh --changed` OK.
- Not yet: the hand check on Windows (T515's run and the owner checklist).
- Next session should know: in widget tests, a drift DB that streams were read from must be closed while pumping. A
  plain `runAsync(db.close)` hangs (see library_screen_test).

## 2026-12-15 · T513 Auto-sync to the export folder
- Did: `auto_sync.dart`:
  - `AnnotationAutoSync` listens to `AnnotationsRepo.changes` and debounces 1 s per book. Writes are queued one at a
    time; a failure goes to `onError` and the service keeps going; `dispose` drops pending changes.
  - `autoSyncEnabledProvider` (`annotations.autoSync` = "true"), `autoSyncErrorProvider` (shown once in the sheet, then
    cleared).
  - `annotationAutoSyncProvider` runs the service while auto-sync is on; the shell watches it; with no folder it
    writes nothing.
- Did: the Notes sheet's footer has an **Auto-sync** switch: one semantics node (toggled, label, hint), in theme
  colours, no teal. Turning it on with no folder asks for one, stores the setting and writes this book at once.
  `appTestOverrides` stubs the service for shell tests.
- Verified:
  - Service tests in real time at a 100 ms debounce (5 tests): one write after the debounce; quick edits give one
    write; books are independent; a delete is a change; a failure is reported and the next change still writes;
    dispose drops pending writes. The default debounce is 1 s.
  - End to end (in-memory DB, real providers, temp folder, real 1 s debounce): add → file in **1037 ms**, delete →
    file in **1034 ms** (budget 5 s).
  - Switch widget test (picks the folder, setting = true, toggled semantics, "Exported …").
  - `verify.sh --changed` OK.
- Next session should know: the service tests could not use testWidgets' fake clock. Even the one-change case hung
  there (not root-caused; the same code passes in real time and end to end), so they use plain `test` with a short
  debounce.

## 2026-12-15 · T514 Android: export folder through SAF
- Did: Kotlin:
  - `SafExport.kt` finds `name` at the top of the tree, or creates it as `application/octet-stream` so providers keep
    the `.md` name, and writes it with mode "wt" (truncate).
  - `MainActivity` channel `boooookkkss/saf`: `pickTree` takes `write: true` (persisted read+write grant); new
    `writeFile` (on the worker thread) and `hasWriteGrant`; `release` takes `write`.
- Did: Dart:
  - `SafExportFolder` stores the tree URI in `annotations.exportFolder`; `current()` is null if the grant was revoked.
  - `SafExportTarget` labels the tree, e.g. "Documents/Vault".
  - `exportFolderProvider` picks SAF on Android and a disk folder elsewhere.
- Verified:
  - 4 channel tests (mocked).
  - **Emulator check (emulator-5554, API 36):** a temporary integration test (removed afterwards) called
    `pickTree(write)`, and the DocumentsUI picker was driven over adb (Documents › Vault › Use this folder › Allow).
  - It wrote `Emma.md` twice through the real channel. `adb shell` showed `/sdcard/Documents/Vault/Emma.md` = "first
    version" (14 B), then "second" (7 B): replaced in place, no "(1)" copy, no ".txt". The grant persisted
    (`hasWriteGrant` true).
  - `verify.sh --changed` OK.
- Known limit: a SAF write is not atomic, because SAF has no rename-over (noted in `ExportTarget.write`). Files are
  small, so a crash mid-write would leave a short file that the next export fixes.

## 2026-12-15 · T515 Annotations integration tests on Windows and the emulator
- Did: `app/integration_test/annotations_test.dart`, run in the real app on a real book:
  - a mouse drag on Windows, or a long press and drag on Android, selects text; the toolbar's green → a stored highlight;
  - tapping the highlight → Note → saved;
  - leave and reopen → still stored and painted;
  - two relayouts (24 pt / 40 pt margins, then 12 pt / 8 pt): the glyphs inside the range still spell the quote, and
    the page paints it;
  - a bookmark at a later chapter from the sheet;
  - the Notes list jumps to the highlight and to the bookmark (the mark is shown);
  - Export… writes the .md (frontmatter, quote words, the note, a location heading, counts);
  - Auto-sync on, then a change → the file within 5 s.
- Bug found and fixed: auto-sync never ran while the reader was open. The reader route is outside the shell, which
  was the only listener. Now `AutoSyncHost` (app builder, next to `ResumeRescan`) keeps it alive under every route.
- Verified:
  - **Windows** (P&P fixture): green in 38 s. Highlight at 2:8374..8493; quote intact on page 55 (24 pt) and page 20
    (12 pt). **Auto-sync: change → file in 1045 ms.**
  - **emulator-5554** (generated EPUB): green in 36 s. Quote intact on page 60 and page 12. **Auto-sync 1031 ms.**
  - All 174 app tests; `verify.sh --changed` OK.
- Features: F-ANN-01, F-ANN-02, F-ANN-03, F-ANN-04 → passes (bookmark removal by T509's widget test; the rest end to
  end on both platforms; re-anchoring on EPUB, PDF and the one-chapter book by T507's engine test).
- Not covered: the real folder dialogs are faked in this test (the Windows `getDirectoryPath` dialog; the SAF picker
  was checked by hand in T514).

## 2026-12-15 · Phase 5 close: gate interrupted
- Tickets 501–515 done; **516 blocked** on the owner's MB-cap decision (OWNER_TODO "From M5").
- Gate started (`verify.sh --full` → `flutter build windows` → `flutter build apk --debug` → emulator integration
  tests), but Claude Code stopped it, and the emulator, because the machine ran low on memory. It got as far as the app
  unit tests inside `verify --full` (147 passed, none failed). The builds and the emulator run never started. Not
  rerun automatically.
- Not yet done: the full gate, the M5 evaluator review (`harness/reviews/M5.md`), and the owner checklist.

## 2026-12-15 · T517 Gate fixes: mid-frame scroll ticks and stale-layout page text
- Found by the M5 gate:
  1. `pdf_dark_theme_test` (Windows) failed with "Build scheduled during frame". A scroll notification during layout
     (the relayout after a theme change) ticked `_pagesMoved`, and `SelectionHandles` called setState mid-frame.
     Fix: `PagesMoved` delivers a mid-frame tick after the frame. Test red → green.
  2. `annotations_test` (emulator) hit an uncaught `ReaderException(range): page 77 out of range [0, 70)`. The note
     sheet's keyboard relays the book out, and work started for the old layout asked for pages that no longer exist.
     Fix: the failures are dropped in `_reportTop`, `_loadChapter`, `_loadPageSize`, both views' `_resolveJump`, the
     paged `_turn`, `_refreshBookmark` and `hitBoxes`. `PageGeometry.pageText` no longer keeps a failed fetch. Fake
     `failPageText`; the scroll case went red → green.
  3. After that fix, the emulator showed `RangeError` in `ScrollReaderViewState.extentOf`. Between a relayout to fewer
     pages and its jump landing, the list was built around the old `_anchorPage`, so it asked new-layout tables for
     old page numbers. Fix: both views clamp their page into the new layout on a layout change, and table lookups are
     bounds-checked. The fake gained `pagesPerChapter` (settable) and `pageTextDelay`, so the gap is reproduced:
     red with the emulator's exact error → green.
- Verified: 99 reader + annotation tests; the emulator annotations test green twice; Windows suite green.

## 2026-12-15 · M5 gate (rerun on request): green after T517
- Run step by step in the foreground (the first attempt was stopped for low memory).
- `verify --full` parts: fixtures check OK; format, analyze and unit tests for every package OK (app 179); native C
  tests 51/51.
- **Windows integration:** all 9 files green on the final code. `scroll_perf` (profile, `flutter drive`): EPUB 5122
  frames / 30 s, worst 2 ms; PDF 5131 frames, worst 7 ms; tile cache ≤ 149.9 of 150 MB.
- `flutter build windows` OK; `flutter build apk --debug` OK (both rebuilt on the final code).
- **Emulator (emulator-5554, API 36, 2 GB):** 10 passed, 5 skipped (desktop-only, as at M4), 0 failed. annotations_test
  green twice after T517.
- **Auto-sync, change → file:** Windows 1028–1045 ms; emulator 1031–1063 ms (budget 5 s).
- The gate found 3 defects, all fixed in T517 (see its entry). Not flaky afterwards in the runs above.
- Open: T516 (blocked on the owner's MB cap). Next: the M5 evaluator review.

## 2026-12-15 · M5 review
- `evaluator` wrote `harness/reviews/M5.md`: READY FOR OWNER (no failed step; scores: correctness 3, contracts 3,
  tests 4, budgets 3, design 3). It re-ran `verify.sh` (OK), `--native` (51/51), the Windows annotations integration
  test (auto-sync 1031 ms) and a Windows debug build.
- Its 7 defects became tickets 518–524, all blocking 599: D1 long quotes cut in export, D2 cross-chapter export,
  D3 note marker on every page, D4 budgets unmeasured with highlights, D5 re-anchoring floor, D6 auto-sync flush and
  catch-up, D7 ornament bookmark icon.
- Next: fix 518–524, then give the owner checklist (M5.md has 12 items). T516 still waits on the owner's MB cap.

## 2026-12-15 · T524 Bookmark mark uses OrnamentIcon.bookmark
- Did: a page's bookmark mark is drawn with design_system's `OrnamentIconPainter(OrnamentIcon.bookmark)` (20 dp, stroke
  1.5, theme `dim`), as VISUAL_SPEC §3.8 asks, instead of Material's `Icons.bookmark`.
- Verified: the bookmark widget test finds the ornament painter (icon, stroke) at `bookmark-mark-5`; `verify.sh
  --changed` OK. The owner judges the look (M5 checklist item 8).

## 2026-12-15 · T520 Note marker only after the note's last glyph
- Did: `AnnotatedPage` gives a note's `PaintedRange` a marker only on the page holding the range's last code unit,
  (end.chapter, end.offset − 1). Page text includes separator glyphs, so that unit is on exactly one page. A range
  ending at a chapter's offset 0 (selections never do) is marked only where the next chapter starts on the same page.
- Verified: new widget test, a note over chapter 1 offsets 90..110 (pages 4→5): no marker on page 4, marker on page 5.
  It was red before the change. 41 annotation tests pass; `verify.sh --changed` OK.

## 2026-12-15 · T522 Re-anchoring needs a minimum context agreement for short quotes
- Did: `reanchor` keeps the winning candidate's prefix and suffix agreement. A quote under 16 squeezed units whose
  best match agrees with none of its stored context is not moved: null, so the verifier marks it "text not found". The
  rule applies only when there was context to agree with: a highlight at a chapter's very start, with no prefix, is
  judged by its suffix. The constant is private (no FINAL API added).
- Verified: 3 new tests, all in the domain package:
  - "Yes." whose scene was edited away, with "Yes." elsewhere: not moved; red before the change.
  - The same quote with its context intact after inserted text: still moves.
  - A chapter-start quote, judged by its suffix: still moves.
  - The domain package passes (100 tests, including the 300-case property test); `verify.sh --changed` OK.

## 2026-12-15 · T518 Export long highlights in full
- Did: `AnnotationExporter` takes a `FullTextLoader`, plus `needsFullText`. A highlight whose stored quote is shorter
  than its range (capped at 1,000 units, or crossing chapters) is exported with its full text, read from the book at
  export time. The provider opens the book in the engine (off the UI isolate) and calls `readFullTexts`, which uses
  `rangeText`, the same text Copy gives.
- `renderMarkdown` is unchanged: the exporter passes it copies of those annotations with the full quote. If the book
  cannot be read, the stored quote is exported followed by "…".
- The Notes list still shows the stored quote; rows are cut at 4 lines with an ellipsis anyway.
- Verified (exporter tests on an in-memory DB with the fake document):
  - a 3,000-unit highlight exports in full, though its stored quote is 1,000;
  - an unreadable book gives the stored quote + "…";
  - short highlights never trigger a read.
  - `verify.sh --changed` OK.
- The analyzer caught a real bug in the first draft: the book closed before the text was read (missing `await` inside
  `try`).

## 2026-12-15 · T519 Export cross-chapter highlights in full
- Did: the same change as T518. `needsFullText` is true for any range that crosses chapters, and `readFullTexts` joins
  the chapters' parts with a blank line, as `rangeText` and Copy do. In Markdown both parts appear as paragraphs of the
  one `>` quote.
- Verified: exporter test, a highlight from the end of chapter 2 into chapter 3 exports chapter 2's tail and chapter 3's
  head (both parts were checked).

## 2026-12-15 · T523 Auto-sync flushes on pause/exit and catches up on start
- Did (`auto_sync.dart`, `exporter.dart`):
  - `AnnotationAutoSync.flush()` writes every pending change at once; `dispose` flushes instead of dropping.
  - `AutoSyncHost` (now stateful) flushes on app hide and pause, and on a desktop exit request before answering
    `exit`.
  - `annotationAutoSyncProvider` returns the service, or null when off. 5 s after it starts (`autoSyncCatchUpDelay`:
    app start, or the switch turned on), it rewrites every annotated book once, to catch up on changes made while
    auto-sync was off.
  - `AnnotationExporter` runs one export at a time (`_serial`): manual Export…, Export notes…, auto-sync and the
    catch-up share the queue, so writes of one file never overlap.
- Known limit: there is no "changed since" query, and adding a settings key would touch the FINAL data contract. So
  the catch-up rewrites every annotated book (idempotent; the files are small). A book whose highlights were all
  deleted while auto-sync was off keeps its old file until its next change.
- Verified:
  - Service tests: dispose writes 'a' and 'b' at once and nothing later; flush writes now while later changes still
    debounce.
  - Exporter test: three concurrent exports never overlap (max 1 in flight; writes in order).
  - End to end: a highlight made before auto-sync started appears in the file after the catch-up (≥ 5 s, < 10 s).
  - 48 annotation tests pass; `verify.sh --changed` OK.

## 2026-12-15 · T521 Budgets with annotations: open and scroll with highlights
- Did: `app/integration_test/annotations_perf_test.dart` (profile only). For P&P and `fixtures/one-chapter.epub` it:
  - adds 50 highlights and notes over the first 45 pages, captured from the real text;
  - reopens on the cached layout, timing first page and first tile;
  - scrolls 30 s at 1000 px/s through them, recording frame timings and how often the tile cache is empty.
  `--dart-define=BK_ANNPERF_COUNT=0` runs the same flow without highlights.
- Measured (Windows, profile):

  | Book | Highlights | Reopen | Scroll worst frame | Blank-tile samples |
  |---|---|---|---|---|
  | P&P | 0 | 301 ms | 3 ms | 0 |
  | P&P | 47 | 309 / 328 ms | 4 / 2 ms | 0 |
  | one-chapter | 0 | 939 ms | 3 ms | 0 |
  | one-chapter | 50 | 952 / 939 ms | 4 / 2 ms | 0 |

  Highlights cost about 10 ms at open and nothing measurable while scrolling. The review's worry (D4) is answered,
  and no deferral is needed.
- Found: the one-chapter book misses the 400 ms open budget with or without annotations. It was this slow before
  Phase 5 (the giant chapter's text is rebuilt on open). Filed as **T525** (blocked; owner decision; not an M5
  blocker). The test holds P&P to 400 ms and the one-chapter book to < 1200 ms as a regression guard.
- Not measured: the emulator in profile.

## 2026-12-15 · M5: review defects fixed; ready for the owner
- Review tickets 518–524 are done:
  - 518 and 519: full-text export;
  - 520: note marker only on the last page;
  - 521: budgets measured with highlights;
  - 522: re-anchoring floor;
  - 523: auto-sync flush, catch-up and one write queue;
  - 524: ornament bookmark.
- New: T525 (one-chapter books reopen in ~940 ms; it predates annotations). Blocked on the owner; not an M5 blocker.
- Re-check after the fixes:
  - `verify.sh`: all packages OK.
  - **Windows integration:** 8/8 files green, plus the profile scroll and annotation perf tests.
  - `flutter build windows` OK; `flutter build apk --debug` OK.
  - **Emulator:** 5 files pass, 4 desktop-only skip (as at M4).
  - **Auto-sync:** 1034 ms on Windows, 1033 ms on the emulator.
- Still open, needing the owner:
  - T516: the MB cap;
  - T525: the giant-chapter open;
  - 599: acceptance after the owner checklist.

## 2026-12-15 · M5 accepted
- The owner tested and accepted ("Everything is perfect").
- Gate results:
  - `verify.sh` OK for every package (app 187 tests); native 51/51.
  - Windows integration all green, plus profile scroll (worst frame 2–7 ms) and annotation perf.
  - `flutter build windows` and `flutter build apk --debug` OK.
  - Emulator: 10 pass, 5 desktop-only skip, 0 fail.
  - Auto-sync about 1.03 s on both platforms.
- Features: F-ANN-01..04 pass.
- Review: `harness/reviews/M5.md` (defects D1–D7 fixed in 518–524).
- Carried over, owner decisions: T516 (chapter-text cache MB cap) and T525 (one-chapter books reopen in ~940 ms).
  Also the ZWSP proposal 511, the highlight palette, and a review of the frozen annotations spec (OWNER_TODO).
- Owner request at acceptance: an app-wide **Notes** view over one chosen folder with subfolders. Proposed for
  Phase 6 (`harness/proposals/600-notes-tab.md`, Phase 6 note 4 in prompts.md), to be decided at the Phase 6 kickoff.
- `harness/CURRENT_PHASE` → 6.

## 2026-12-15 · T601 WordNet builder: sample data, licence and the database schema
- Did: `packages/dictionary` builder (`package:dictionary/builder.dart`: line parsers + `buildWordNetDb`), a committed
  25-synset sample in WordNet format (`test/data/dict/`), WordNet's LICENSE as `assets/WORDNET-LICENSE` (also stored in
  the database's `meta`), `tool/build_wordnet_db.dart` (wrapper over `packages/dictionary/bin/build_wordnet_db.dart`,
  so sqlite3's build hook runs in the package that depends on it), `.gitignore` for the built database.
- Verified: 11 builder tests; `verify.sh --changed` OK; real run `dart run tool/build_wordnet_db.dart --download`:
  3 s, tarball sha256 matched the pin, **147,306 words / 117,659 synsets / 206,941 senses / 7,979 antonyms / 6,050
  exceptions** (WordNet 3.0's published counts), `running`→`run`, `ran`→`run`, `mice`, `geese`, `better` in exceptions.
- Sizes (real): database **20.8 MB**, `.gz` **9.3 MB** (spec estimated 25–30 / 10–12; T622 corrects the spec).
  `.gz` sha256 `34bf2d5b…` is for this build only (the `built` timestamp changes it on every rebuild; the final upload's
  hash comes from the build that is uploaded).
- Dependencies: `sqlite3 ^3.9.3` (simolus3, same author as drift; already in the lockfile as drift's dependency) and
  `crypto ^3.0.8` (dart-lang, already used by domain) added to `packages/dictionary`.
- Decisions: owner's `F-VOC-05` entry committed separately (their edit). No tarball or database is committed.
- Next session should know: **the GitHub repo is PRIVATE**; a phone cannot download a private release asset, so the
  hosting decision (make the repo public, or host the `.gz` elsewhere) is needed before T603's real URL (owner).
  Build output is `build/wordnet/` (git-ignored). Next ticket: T602 (lookup + morphy).

## 2026-12-15 · T602 Dictionary lookup with morphy lemmatisation in a worker isolate
- Did: `Dictionary.open(File)`, `lookup`, `lemmas`, `close` over a long-lived worker isolate (`WordNetDictionary`); pure
  `morphy` (exception list, then WordNet's detachment rules; NLTK's procedure) and `normaliseQuery`; `WordNetQuery`
  (prepared statements, per-lemma part-of-speech and exception caches) inside the worker.
- Contract: **owner approved `Sense.lemma`** (proposal 602, APPLIED): "running" returns the noun *running* and the verb
  senses of *run*; `Entry.word` is the queried form when it is a lemma, else the first lemma. dictionary.md updated.
  Also added `senses.seq` (position of a word in its synset) to the database so synonyms keep WordNet order (schema
  version still 1, never shipped).
- Verified: 18 lookup tests (running/ran/mice/parties/boxes/studies/was/geese/better, rank and synonym order,
  antonyms, normalisation incl. curly apostrophes and underscores, unknown/empty, 50 parallel lookups, `lemmas`, missing
  and junk files → `DictionaryUnavailable`, worker isolate name ≠ caller, close idempotent); `verify.sh --changed` OK.
- Next session should know: the real database was built before `seq` existed; rebuild it
  (`dart run tool/build_wordnet_db.dart --download`, 12 s) before any real-data check (T606, T622). Not yet run
  against the real data. A lookup that finds the word in only one part of speech and several lemmas is ordered by lemma
  (queried form first), then noun, verb, adjective, adverb.

## 2026-12-15 · T603 DictionaryStore: bundled copy, download with checksum, status
- Did: `DictionaryStore` / `FileDictionaryStore` (installed copy in `installDir`, optional read-only bundled copy),
  `DictionaryStatus` (NotInstalled, Downloading, Ready, Failed), `DictionaryDownloadFailed` (checksum, network, disk,
  corrupt), `WordNetManifest.current`. Install streams to `.gz.part`, checks the sha256, gunzips in an isolate to
  `.db.part`, validates `meta`, renames; every failure removes the part files. A running install is joined.
  Database validation (`isWordNetDb`) runs in an isolate; results are cached by path, size and mtime.
- The database build is now reproducible (`meta.built` is a fixed stamp in the tool): two builds give identical bytes,
  so the manifest pins `.gz` sha256 `7905a1ce…c177`, 9,981,287 bytes (replaces the first build; it has no `seq`).
- Verified: 14 store tests against a local `HttpServer` (good file, flipped byte → checksum, cut-short body, 404, refused
  connection, retry after failure, two concurrent installs = one request, ready → no request, bundled in place,
  installed beats bundled, corrupt installed ignored/replaced/falls back, remove keeps the bundled copy); 43 package tests;
  `verify.sh --changed` OK.
- Owner: the real URL is a release asset of a PRIVATE repo: an unauthenticated phone gets a 404 (OWNER_TODO). The
  owner's uploaded asset is the first build and must be replaced.
- Next session should know: the store has no Flutter dependency; the app supplies `installDir`
  (application support dir + `wordnet`) and the Windows bundled path (T606).

## 2026-12-15 · T604 Text helpers: sentenceAround and wordSpans
- Did: `sentenceAround` (boundaries . ! ? … 。！？ and line breaks; closing quotes stay; not after Mr/Mrs/Dr/St/e.g./i.e./
  initials or "etc." before a lowercase word; collapsed; cap 400 with "…" at a word boundary near the word; surrogate
  pairs never split; offsets clamped) and `wordSpans` (letter+mark runs with ' ’ - between letters), in
  `packages/dictionary/lib/src/text/text.dart`.
- Verified: 19 tests (P&P first chapter, abbreviations, quotes, CJK marks, line breaks, long English and Thai texts,
  clamping, two random property tests of 400 and 300 cases); `verify.sh --changed` OK.
- Decisions: a line break ends a sentence (chapter text separates paragraphs with '\n'); the cut result carries "…"
  (counted inside the 400).
- Next session should know: T609 (save) calls `sentenceAround` on `chapterTextRange` ±600; T610 uses `wordSpans` on the
  glyph text of a page (digits and emoji are not words).

## 2026-12-15 · T605 Domain VocabCard and data schema v3: VocabRepo
- Did: domain `VocabCard`, `VocabSnapshot`, `VocabSense` (JSON round trip; `tryParse` never throws). data: schema v3
  (`vocab` gains `lemma`, `chapter`, `startOffset`, `endOffset`, `prefix`, `suffix`; the migration backfills
  `lemma = lower(word)`), dumped schema v3 + regenerated `test/drift/app/generated`, `VocabRepo` / `DriftVocabRepo`
  (dedupe, tombstone delete, `watchAll`/`watchBook`/`watchLemma`, `watchSavedForms` with distinct, `changes`),
  `AppDatabase.vocab`, op sink writes.
- Verified: domain 107 tests (4 new groups), data 44 tests (11 vocab tests, schema v3 creation test, a v2→v3 migration
  test that keeps a vocab row and fills its lemma); `verify.sh --changed` OK.
- Decisions: a stored range is single-chapter and its quote is the word (the table has no separate quote column); the
  dedupe key is (lemma, book, chapter, start) with an anchor, else (lemma, book, sentence); `watchSavedForms` emits only
  when the set changes (underline repaint churn).
- Next session should know: `AnnotationsRepo.watchAll` is still T617. The app's `schemaVersion` assertions elsewhere
  (database_test) now expect 3.

## 2026-12-15 · T606 App wiring: dictionary providers, Windows bundling, the real database
- Did: `app/lib/features/dictionary/dictionary_providers.dart`: `dictionaryStoreProvider` (app support `wordnet/` +
  the Windows bundled path `<exe dir>/data/wordnet/`), `dictionaryStatusProvider` (subscribes before reading the status,
  so no change is lost), `dictionaryProvider` (null until a database is ready; reopens only when the ready path changes;
  progress events do not touch it), `dictionaryInstallProvider`. `app/windows/CMakeLists.txt` installs the git-ignored
  `app/windows/wordnet/wordnet-3.0.db` and WordNet's licence into `data/wordnet/`, with a warning when the database is
  absent. `dictionary` added to the app's dependencies. Build command documented in dictionary.md.
- Verified: 8 provider tests (fake store); `integration_test/dictionary_bundle_test.dart` on Windows against the REAL
  database in the REAL bundle (status Ready/bundled, running → verb *run*, mice → mouse, lemmas(ran) ∋ run); `verify.sh
  --changed` OK (app 195 tests); `flutter build windows` OK, the Release bundle holds `data/wordnet/wordnet-3.0.db` and
  `WORDNET-LICENSE`.
- Decisions: `Ref`-free helper `_watchStatus` shared by the status and ready-path providers.
- Not yet: F-VOC-01 stays `passes: false`: step 1 is verified on Windows, step 2 (Android download + checksum) needs the
  emulator run in T621 and the real URL (OWNER_TODO).
- Next session should know: reading a StreamProvider's `.future` with no listener never completes (Riverpod pauses it):
  tests must `container.listen` first (the app always watches). `app/windows/wordnet/wordnet-3.0.db` is a local copy
  of `build/wordnet/wordnet-3.0.db` (git-ignored).

## 2026-12-15 · T607 Lookup popup: popover and sheet with all states
- Did: `app/lib/features/dictionary/`: `LookupController` (state machine: loading, found, no entry, not installed,
  downloading, failed; trail + Back for synonym taps; fed by `attachDictionary`/`attachStatus`, so it is plain to test),
  `LookupContent` (lemma in `vaultWord`, "from “ran”", per-lemma and per-part-of-speech groups, 3 senses each with
  More (n), gloss, first example, synonym and antonym chips that look up in place, download/progress/retry with the
  checksum error named, a `saveBar` slot for T609), `LookupPopup` (desktop card or reader sheet in the theme's surface),
  `showLookup` (popover via a transparent dialog: Escape and a tap outside close; phone: modal sheet) and `PopoverLayout`
  (below the word, above when no room, clamped, centred without an anchor).
- Verified: 11 controller tests, 25 popup/layout tests (every state, More, synonym + Back, Save slot only under an entry,
  no teal in any text, Escape, outside tap, scrim tap), 3 goldens (popover Ink, popover Paper, sheet Ink) viewed; app
  `verify.sh --changed` OK.
- Decisions: the sheet/popup contain no teal: the progress bar uses the theme's text colour. "About 10 MB" in the
  not-installed text (the .gz is 9.5 MB).
- Next session should know: goldens render with Ahem blocks like the others, and flutter_test draws shadows as a solid
  halo (not the real look). T608 calls `showLookup(context, word:, theme:, popover: formFactor == desktop, anchor:)`;
  T609 passes `saveBar`.

## 2026-12-15 · T608 Lookup triggers: double-click and the toolbar's Look up
- Did: `DoubleClickDetector` (two primary-button mouse presses within 500 ms and 4 dp, from raw pointer events in
  `SelectionGestures`; no `DoubleTapGestureRecognizer`, so nothing is delayed). The lookup opens when the second press is
  released without having become a drag, and is scheduled as a microtask so the reader's own tap handler (which clears a
  selection) has run first. `PageRegistry.singleWord` (word characters only, no gaps, at most 40 letters, read from the
  pages on screen) drives the toolbar's **Look up**, placed after Copy and before Delete. `ReaderBody._lookup` calls
  `showLookup` (popover next to the word on desktop by `formFactorFor`, reader sheet on a phone) and clears the
  selection when the popup closes. `ToolbarActions` gained `lookup`.
- Verified: 6 detector unit tests, 13 widget tests (desktop popover, phone sheet, paged mode, click-then-drag, too far,
  too slow, touch double-tap ignored, a single click toggles the chrome on the next frame, Look up shown for one word
  and for exactly 40 letters, hidden for two words and for 41 letters); `verify.sh --changed` OK.
- Decisions: the double-click window is 500 ms (Windows' default; Flutter has no platform API for it). Pointer events in
  tests carry their own clock: `createGesture().down(at, timeStamp: …)`.
- Next session should know: T609 passes `saveBar` into `showLookup` from `_lookup`, with the sentence from the doc text.

## 2026-12-15 · T609 Save to Vault from the popup
- Did: `VocabSaver` (range with context via `captureRange`, the sentence from ±600 units with `sentenceAround`, the snapshot
  of the first 3 senses and at most 8 synonyms each, lemma from the entry or the lower-cased word; `trimBookWord` cuts
  punctuation off the word and moves the anchors with it), `LookupSaveBar` (Save to Vault, or Saved + Remove when a card of
  this lemma starts at this anchor; hidden while a synonym is shown, because Save belongs to the word in the book),
  `bookVocabProvider`, and `ReaderBody._lookup` passes the bar to `showLookup`.
- Verified: 11 tests: card has sentence, book, range, prefix and snapshot; a form is filed under its lemma; Remove
  tombstones and Save returns; a word not in WordNet saves without a snapshot; Saved shows on a second lookup; the saver
  twice at one place makes one card and another place another; no bar on a synonym; `verify.sh --changed` OK (256 tests).
- Decisions: the dedupe is the repo's (T605), the saver just calls `add`.
- Next session should know: a Drift stream cancelled mid-test makes `db.close` at tear-down hang under fake async. The
  trigger tests stub `bookVocabProvider` for that reason; keep it in mind for any widget test that opens and closes a
  popup over a real in-memory database. A hung `flutter_tester` also locks `build/native_assets/windows/sqlite3.dll`.

## 2026-12-15 · T610 Dotted underlines for saved words (anchored ranges)
- Did: `pageWords` (words of a page's glyph runs with their chapter offsets; a gap or a chapter change splits a word),
  `LemmaResolver` (one `Dictionary.lemmas` batch for the words not yet asked, remembered while the dictionary lives; a
  failing dictionary leaves exact forms working), `matchSaved` (lower-case form in the saved set, else a cached lemma in
  it; returns pending words), `UnderlinePainter` (round dots 1.5 dp, 3 dp apart, along the word's line rectangles, colour
  `ReaderTheme.accent`), `savedFormsProvider`/`lemmaResolverProvider`. `AnnotatedPage` computes the underlines when the
  text, the saved set or the resolver changes (exact forms at once, lemma matches after the batch) and paints them below
  highlights; nothing runs while the set is empty. `RegisteredPage.underlines` + `PageRegistry.underlineAtGlobal`; a
  tap on an underlined word opens its popup, after the existing highlight tap, before page turns.
- Verified: 19 new tests (words/offsets, gaps, chapters, curly apostrophes; matching with and without the dictionary;
  resolver batching and failure; painter dots; in the reader: saved "run" underlines running/ran/Run in the accent,
  nothing saved draws nothing, no dictionary gives exact forms only, removing the card removes the underline, the same
  word underlines in a second book, a tap opens the popup, and after size/margin/theme changes on an EPUB, a PDF and a
  one-chapter book the underlined offsets still spell the word); golden of the dots in all six themes viewed;
  `verify.sh --changed` OK (275 tests).
- Decisions: a highlight tap wins over an underline tap (so vocabulary that is also highlighted stays editable). T609's
  test of "Saved on a second lookup" now taps the underlined word instead of double-clicking.
- Next session should know: `savedFormsProvider` must stay `autoDispose`. A non-autoDispose Drift stream left in a test
  container makes `db.close` hang (fake-async microtasks never run), which looked like a hang in `notes_test`.

## 2026-12-15 · T611 Underline budget: no cost to scroll
- Did: `test/features/dictionary/vocab_underlines_perf_test.dart` (300-word page of 2,209 glyphs, 50 saved forms, the
  dictionary answering at once) and `integration_test/vocab_perf_test.dart` (profile only, Windows: P&P, the 100 commonest
  words of its first 46 pages saved, real bundled dictionary, 30 s scroll at 1000 px/s).
- Measured:
  - Unit, JIT test VM, median: cold (new resolver, words + match + lemma batch + rematch) **0.36 ms**; cached lemmas
    **0.17 ms**; rematch only **0.05 ms**. Budget 5 ms.
  - Profile, Windows (`flutter drive --profile -d windows`): **5,128 frames in 30 s; build p99 0.5 ms; worst frame 4 ms**;
    underlines drawn in 289 of 289 samples (about 2,170 dots a sample); dictionary open. T521's worst was 8 ms or less
    with highlights.
- Decisions: the profile test asserts the 32 ms ceiling and that underlines really were drawn (more than half the
  samples), so it cannot pass on an empty set. `BK_VOCABPERF_COUNT=0` gives the no-words baseline.
- Next session should know: the dictionary hop (isolate round trip against the real database) is T622's measurement.

## 2026-12-15 · T612 Notes folder: subfolders, Books/, settings carry over
- Did: `SettingsKeys.notesFolder`, `notesAutoSync`, `notesLayoutVersion` (the Phase 5 keys stay, read-only fallback);
  `NotesSettings` (`features/notes/`): the first read copies a missing new key from its old name, never overwrites, and a
  carried-over "false" stays "false". `ExportTarget` gained `subfolder`, `list`, `read`, `delete`; `DirectoryExportTarget`
  implements them on worker isolates (list ignores folders and `.tmp`; the temp-and-rename write is unchanged);
  `SafExportTarget` carries a `path` below the tree and sends `mkdir`, `list`, `readFile`, `deleteFile` over the channel (the
  native side is T613). `AnnotationExporter` writes through `subfolder('Books')`; the footer and auto-sync use
  `notesSettingsProvider`; the footer shows the folder. `test/support/memory_export_target.dart` is the in-memory fake.
- Verified: 15 new tests (settings: old only, both, neither, off carried as off, new writes, watch; directory target:
  subfolder, list, read, delete, no temp file left; SAF: calls and paths); the Phase 5 exporter, auto-sync (T513/T523),
  footer, SAF and library tests were moved to the new keys and `Books/` with the same assertions; `verify.sh --changed` OK.
- Decisions: the exporter is handed the notes folder and resolves `Books/` itself, so every caller (sheet, footer,
  auto-sync, catch-up) lands in `Books/` the same way. On Android, exports fail with a missing-method error until T613 adds
  the native calls.
- Next session should know: T614 uses `layoutVersion` and `list/read/delete`; T619 will use `subfolder('Vocabulary')`.

## 2026-12-15 · T613 Android SAF: subfolders, list, read and delete
- Did: `SafExport.kt` now works on a folder path below the tree: `write` (folders on the way are made; truncate and
  rewrite as before), `mkdir` (find or create), `list` (files only; empty for a missing folder), `read` (null when
  missing), `delete` (a missing file is fine). `MainActivity` routes `writeFile`, `mkdir`, `list`, `readFile`,
  `deleteFile` through one `export()` helper on the plugin's own thread; errors are typed: `no_grant` for a lost
  permission, else the operation's name. The Dart side was done in T612 (`path` argument on every call).
- Verified: `integration_test/saf_notes_test.dart` passed on the emulator against the real Documents provider: picked
  `Documents/Vault`, made `Books/` and `Vocabulary/` (asking again finds the folder, no "Books (1)"), wrote, listed, read
  back (including non-ASCII), replaced (truncated), deleted, double-deleted, read a missing file as null, and released the
  grant. `verify.sh --changed` OK.
- Decisions: the test is skipped unless `--dart-define=BK_SAF_PICK=true`, because the system folder picker must be
  answered; `tool/android_saf_picker.sh` does it on the emulator (it taps "Use this folder" and "Allow"; it worked first
  time because the picker opened on `Documents/Vault`). The folders it makes stay in the test tree (the API has no
  folder delete).
- Next session should know: the emulator `bk_pixel` was started by this session and is still running.

## 2026-12-15 · T614 Migrate flat exports into Books/
- Did: `NotesMigration.run(target)` (`features/notes/notes_migration.dart`): lists `*.md` in the folder root, reads each,
  keeps those whose frontmatter has a `book_id` of a library book (`bookIdOf`: first `---` line, the `book_id: "…"` line
  before the closing `---`, escapes undone, BOM and CRLF fine), exports that book into `Books/` with the normal exporter,
  deletes the flat file only after that succeeded, and sets `notes.layoutVersion = 2` when every file moved. A failure
  leaves the flat file and the version at 1 (the next start retries); other files carry on. `notesMigrationProvider`
  (kept alive by `AutoSyncHost`) runs it `autoSyncCatchUpDelay` after start whenever a folder is set, and again when another
  folder is picked (`NotesSettings.setFolder` resets the version to 1 for a different folder); a failure goes to
  `autoSyncErrorProvider` (the Notes sheet shows it once).
- Verified: 15 tests: our file moves and its replacement is a fresh export; no `book_id`, an unknown id, no frontmatter,
  `book_id` outside the frontmatter, non-`.md` files and folders all stay; a failing write keeps the original and the retry
  works; one failure does not stop the rest; a second run changes nothing; two flat files of one book both move; a new
  folder restarts it; parser cases; the provider (moves at start, nothing without a folder, failure shown once); and the real
  directory layout (no temp file left). `verify.sh --changed` OK.
- Decisions: a stale flat file whose book has no annotations now becomes an (empty) export in `Books/`, which is what a
  normal export of that book is. `appTestOverrides` stubs `notesMigrationProvider` like it stubs auto-sync.
- Next session should know: T613's emulator test exercises the same target methods the migration uses.

## 2026-12-15 · T615 Vault screen: Words | Notes, the Words list and card detail
- Did: `VaultScreen` (replaces the placeholder): the shared `ScreenTopBar` (extracted from `PlaceholderScreen`, same look),
  a **Words | Notes** switch made of `LibraryChip`s (no new tab; DESIGN §6 tab bar unchanged), and `WordsSection`: search
  (word, lemma, saved glosses and synonyms, sentence, book title; every term must match), book chips (shown when more than
  one book has words, or a filter is set), cards newest first (`WordCard`: lemma in `vaultWord`, first saved sense, at most
  4 synonyms, the sentence with the saved word bold behind a 2 dp bar, book title in caps), swipe left to remove (hidden at
  once, deleted behind it: `Dismissible` asserts if its item stays in the tree), empty state (quill ornament + "Look up a
  word while reading and save it here."), 720 dp column on a wide window. Notes is a one-line placeholder until T617.
  `WordDetailSheet`: every saved sense and synonym, the sentence, book, **Open in book** and **Remove**. Open in book
  (`openCardInBook` + `locateCard`) opens the book in the engine, checks the quote at the stored anchor, else `reanchor`s in the
  same and neighbouring chapters, and sets `readerStartProvider` to that place (the stored place if the word is gone); a book
  not on this device (cloud-only, or not in the library) disables the button and says so.
- Verified: 12 logic tests (filtering, bold span, locate: stored place / moved / gone / no range), 16 screen tests (cards,
  order, card content, search, chips, preset filter, detail, cloud-only, book gone, remove, swipe, empty, Notes tab) and 4
  goldens (list and empty, phone 412×915 and desktop 1440×900, all viewed). F-VOC-04 step 1 holds in widget tests.
- Decisions: the book filter, search and section live in providers (`vaultBookFilterProvider` etc.) so T616 can preset them.
  `allVocabProvider` is autoDispose (a non-autoDispose Drift stream hangs test teardown).
- Not verified here: Open in book on a real book (needs the engine) → T621 integration test.

## 2026-12-15 · T616 Book detail: Vocab from this book
- Did: the row shows the number of saved words and is active (opens the Vault, Words, filtered to this book, search cleared);
  with no saved words it stays dim and does nothing. `_LinkRow` got a `trailing` value.
- Verified: row dim at zero; count 2 and tap → Vault with the book filter set; a golden of the active row. **No existing
  golden changed** (they have no saved words, so the row is as before). `appTestOverrides(bookVocab:)` /
  `libraryOverrides(bookVocab:)` feed the saved words in widget tests.

## 2026-12-15 · T617 Notes view in the Vault
- Did: `AnnotationsRepo.watchAll()` (live annotations of every book; ordered in Dart by `updatedAt` then `createdAt`,
  newest first, because `updatedAt` lives in the `hlc` string column). The Vault's **Notes** section: search (quote, note,
  book title; every term must match), chips All · Highlights · Notes · Bookmarks, annotations grouped by book (group with the
  newest annotation first, each group in reading order) under a `SectionCaps` heading with a count; a row = colour dot (a ring
  for a bookmark), the quote, the note in italics, and "Part N" or "p. N" (fixed-layout formats) from the stored chapter, so
  **no book is opened to draw the list**. A tap sets `readerStartProvider` and opens the reader at the anchor (the T510
  path); a book that is not on this device says "This book is not on this device." Flat list through `ListView.builder`.
  Empty state with the bookmark ornament.
- Verified: data: 3 tests (order across books and after an update, tombstone removal and re-emission, empty). App: 5 logic
  tests (grouping and order, chips, search, combined, empty), 8 widget tests (grouping, row content, chips, search,
  tap-to-open at chapter 5 offset 12, cloud-only, empty, **2,000 annotations: under 60 rows built, the last one built only
  after scrolling**) and 3 goldens (phone, desktop, empty; viewed). `verify.sh --changed` OK.
- Decisions: the Notes group heading is the plain book title (no author). The location of a reflowable book is "Part N"
  rather than its chapter title because the outline needs the book opened.

## 2026-12-15 · T618 Vocabulary Markdown: one note per word
- Did: `renderVocabNote(lemma, cards, now:)`, `exportWordFileName(lemma)` and `VocabExportCard` in `packages/annotations`
  (`src/vocab_markdown.dart`, a `part` of `markdown.dart` so it shares `_yaml`, `_safe` and `displayQuote` without widening that
  file's public API; the spec does not name the package). Note = frontmatter (`word`, `saved` = date of the oldest card, `books`
  as `"[[Name]]"` links in order of first use, `tags: [vocabulary]`, `exported`), `# lemma`, **Definitions** (the senses saved
  with the first card that has a snapshot, with synonyms), **Seen in**: per card, oldest first, `> sentence` with the word in
  `**bold**`, then `— [[Book]] · location`. The bold occurrence is the whole-word one whose preceding text agrees best with the
  stored `prefix` (the spec's "from the card's offsets": the card stores the word's offset in the chapter, not the
  sentence's, so the prefix is what can place it); the first one when none agrees. Inline markup in sentences, glosses and
  synonyms is backslash-escaped (`\ * _ ` [ ] < #`); everything is collapsed to one line so no `---` line can appear in a
  body. `exportWordFileName` = lower-case lemma through the same `_safe` as book names (reserved device names get `_`).
- Verified: 22 tests: snapshots for one card, three cards from two books, a word not in WordNet, markup (`#`, `[[ ]]`, `*`,
  backticks, `<`, `_`), CJK, an empty sentence, no book, no cards; occurrence choice; file names; a property test over 19
  nasty sentences × 6 words (frontmatter is `key: value` only, exactly two bare `---` lines).
- Bugs the tests found and fixed: a gloss with a line break broke the list; a trimmed prefix lost the space that tells
  occurrences apart; the whole-word rule rejected CJK words (same flaw fixed in the Vault card's `sentenceParts`: Han,
  Hiragana and Katakana have no word boundaries).
- Decision: followed the FINAL spec's `— [[Book]] · location` line rather than the ticket's `- [[…]]` (the spec is the
  contract).

## 2026-12-15 · T619 Vocabulary export: manual and auto-sync to Vocabulary/
- Did: `VocabExporter` (`features/notes/vocab_exporter.dart`): `exportWord(lemma, notes)` rewrites `Vocabulary/<lemma>.md` or
  deletes it when no card is left; `exportAll(notes)` writes every saved word. It runs on the books exporter's queue
  (`AnnotationExporter.serial`, now public) and takes the book note names from `AnnotationExporter.bookNoteNames()` (the
  allocation `Books/` uses), so `[[links]]` match the files; location labels use the book's outline when the book opens,
  "Part N" when it does not. Auto-sync: `NotesAutoSync` = the books writer plus a second `AnnotationAutoSync` keyed by lemma
  over `VocabRepo.changes` (same 1 s debounce, same flush on pause/exit, same error line); the 5 s catch-up also runs
  `vocab.exportAll`; one switch. `ExportFooter` got `scope` (book / words / books): **Export all words…** in the Vault's Words
  section, **Export all notes…** in Notes, the existing book export in the sheet; folder label, Change folder and Auto-sync as before.
- Layout decision: the footer is the **last item of each scrolling list**, not a fixed bar: the shell overlays the pill and
  the tab bar on the content (phone and desktop), and a fixed footer sat under them (the hit-test warning caught it).
  It shows only when the list has something.
- Verified: 9 exporter/auto-sync tests (files named by lemma; two books → one file, two blocks, two links; links equal the
  `Books/` file names, incl. a same-title book; deleting the last card deletes the file; other files untouched; book that cannot
  be opened → Part N; one queue; real temp folder: a saved word appears and its deletion removes the file within 5 s;
  debounce per lemma and flush writes at once) and 3 footer widget tests. `verify.sh --changed` OK.
- Not verified here: Android end-to-end (T621).

## 2026-12-15 · T620 Settings: Dictionary row
- Did: Settings was still a placeholder, so this builds its screen (VISUAL_SPEC §5.10: top bar with back, group heading,
  `surface` card of radius 16) with the one group the ticket asks for. The **Dictionary** row shows, by status:
  *Ready, bundled* → "WordNet 3.0 · bundled" (no action); *Ready, downloaded* → "Downloaded · 21 MB" + **Remove** (the size is read
  in an isolate; `DictionaryStore.remove`, never the bundled copy); *NotInstalled* → "Not on this device" + **Download · 10 MB**
  (the manifest's size); *Downloading* → "Downloading… 50 %" and a progress bar, no button; *Failed* → the popup's wording
  (a bad checksum is named) + **Retry**. Under it: "WordNet 3.0, © Princeton University" and a **Licence** link that opens
  the full licence text in a sheet. The text is bundled as `app/assets/licenses/WORDNET-LICENSE` (a Flutter asset has to be in
  the app; a test keeps it identical to `packages/dictionary/assets/WORDNET-LICENSE`).
- Verified: 12 tests (each status, Remove and Download/Retry call the store, a failing install does not throw, the licence
  link, the file equality, the MB formatting) and 2 goldens (phone not installed, desktop downloaded; viewed).
  `verify.sh --changed` OK (377 app tests).
- Decision: "Download · 10 MB" uses the `.gz` size (9.98 MB), the actual download; the downloaded row shows the `.db` size.

## 2026-12-15 · T621 Phase 6 integration tests on Windows and the emulator
- Did: `integration_test/vocab_test.dart` drives the whole vocabulary flow on a real book with a **real WordNet database**:
  a tiny one built on the device from the builder's own test sample (`support/wordnet_sample.dart`, the 12 raw sample files as
  Dart strings; `buildWordNetDb`), gzipped and served by a local `HttpServer` (`support/vocab_support.dart`): the first
  response is damaged, so the popup shows the **checksum error** and **Retry** gets the good file. Then: lookup, Save, the
  saved word and its **inflection** underlined (first book) and underlined in a **second book**, the Vault card, **Open in
  book** (reader opens at the word's chapter), **Export all words** (`Vocabulary/<lemma>.md` contains the book's `[[link]]`
  and the bold word), auto-sync on, **Remove** (file gone in about 0.4 s), and the Notes section row opening the reader at
  the annotation. Windows: Pride and Prejudice, double-click with mouse events; Android: a generated EPUB with the words
  injected, long-press then **Look up**. `integration_test/notes_migration_test.dart`: a flat Phase 5 file (with `book_id`)
  moves into `Books/<title>.md`; a note that is not ours stays.
- **Bug found by the test and fixed:** the Vault's word-detail sheet was shown on the shell's nested navigator, so on desktop
  the floating "continue" pill was drawn over its lower edge and took the tap meant for **Open in book** (it reopened the last
  book instead). `showReaderSheet(..., aboveShell: true)` now uses the root navigator for the Vault. Library's own sheets use
  the same call pattern and were not touched here (out of scope; worth a look at M6 review).
- Verified: both tests pass on **Windows** (`-d windows`) and on the **emulator** (`-d emulator-5554`, API of `bk_pixel`);
  `verify.sh --changed` OK (377 app tests). The `--full` gate is run at the milestone.
- Deviation: the Android export step uses a plain folder (`DesktopExportFolder`), as T515 did; SAF itself is covered by T613's
  `saf_notes_test.dart` on the emulator.
- New dependency (owner, please note): **`crypto ^3.0.8` in `app/` dev_dependencies** (Dart-team package, already used by
  `packages/dictionary`), only to hash the test's `.gz`. Nothing ships in the app.
- Not verified: a download from the real GitHub release (private repo, see OWNER_TODO).

## 2026-12-15 · T622 Real WordNet: size, lookup latency, spot checks
- Did: `packages/dictionary/test/real_wordnet_test.dart` (skips unless `BK_WORDNET_DB` or `build/wordnet/wordnet-3.0.db`
  exists). 40 known words (running→run, ran, mice→mouse, better→good, geese, studies, 'ice cream' / `Ice_Cream`, children,
  wolves, went, was, analyses, phenomena, criteria, oxen, …), words that are not English → null, `lemmas`, counts, sizes, latency.
- Numbers (this machine, Windows, release-like Dart VM, worker isolate included):
  - words **147,306**, synsets **117,659** (exact WordNet 3.0 counts);
  - database **21.0 MB** (22,069,248 bytes); `.gz` **9.5 MB** (9,981,287 bytes), so the spec's "25–30 MB / 10–12 MB" were high: corrected;
  - `lookup` over 1,000 random lemmas: **p50 0.47 ms, p95 1.05 ms**, p99 1.62 ms, max 2.33 ms (budget p95 ≤ 50 ms);
  - `lookup` of 500 inflected forms (lemma + "s"): p50 0.20 ms, p95 0.34 ms;
  - `lemmas` for 500 words in one call: **41–65 ms**;
  - the isolate round trip (empty `lemmas`): p50 0.03 ms, p95 0.06 ms.
  Nothing is over budget (p95 ≪ 50 ms, database ≪ 45 MB), so nothing to report to the owner.
- Spec: `docs/modules/dictionary.md` sizes and the popup wording corrected (the ticket asks for this edit).

## 2026-12-15 · M6 gate (ticket 699)
- Gate: `bash scripts/verify.sh --full` OK (format, analyze, every package and app unit/widget test incl. 377 app tests, native C
  tests 51/51, fixtures, all Windows integration tests); `flutter build windows` OK; `flutter build apk --debug` OK;
  `flutter test integration_test -d emulator-5554` OK (the SAF test with `tool/android_saf_picker.sh` OK).
- The first full runs found four things, all fixed (none a product regression except the first):
  1. Vault word sheet: the shell's pill covered its lower edge on desktop (see T621). The Library's folders and organise
     sheets and the Settings licence sheet were opened the same way; they now open above the shell as well (`useRootNavigator`).
  2. `packages/data` test "card ids are UUIDv7 and sort by time" was flaky (order inside one millisecond is random): now waits 3 ms.
  3. T515's `annotations_test` still looked for the flat export file and the Phase 5 settings key, and raced the sheet / jump
     by a fixed frame count under load: it now reads `Books/`, `notes.autoSync`, and waits for what it needs.
  4. Running the whole emulator suite **with the SAF picker helper beside it** makes two unrelated tests fail with "a
     SemanticsHandle was active" (the helper's UI automation turns accessibility on). Run the SAF test with the helper on its
     own: `flutter test integration_test/saf_notes_test.dart -d emulator-5554 --dart-define=BK_SAF_PICK=true`.
- Features: `passes` is flipped only where every acceptance step is verified (see the M6 acceptance entry).

## 2026-12-15 · M6 accepted
- Owner tried the vocabulary flow on the laptop and the phone (release APK) and accepted M6 with two changes, both done:
  1. **Vault Notes: book filter.** Two dropdowns above the chips: **Shelf, collection, tag** (only groups that hold a book
     with notes; headings Shelves / Collections / Tags) and **Book** (that group's books, else every book with notes).
     The list shows the chosen book, or the group's books; another group clears the book; it combines with the chips and the
     search. `buildBookGroups` / `booksWithNotesList` in `notes_logic.dart`; 12 new tests; goldens `notes_phone`,
     `notes_desktop` updated, `notes_group_menu_phone` added (viewed).
  2. **Double-click shows only the meaning.** The selection toolbar (colours, Note, Copy, Look up) is hidden while a dictionary
     popup (popover or sheet) is open; the word stays selected and the toolbar is back for the next selection. Test added.
- Download verified for F-VOC-01: the public release URL answers 200 with the 9,981,287-byte file, sha256 `7905a1ce…`
  (checked without credentials); the owner confirmed the phone download and lookup.
- Release APK fixes (INTERNET permission in the main manifest; lint vital off for JDK 17) are in `6a49e76`.
- `features.json`: **F-VOC-01..05 `passes: true`** (each acceptance step verified: lookup + lemmatisation on the real
  database, Android download with checksum on the emulator and the phone, popup + save on Windows and Android, underlines in
  two books, Vault + `Vocabulary/` export linking the book, Notes section, `Books/` migration).
- `CURRENT_PHASE` -> 7. No evaluator review at M6 (M5 and M10 only).
- Publishing the branch is left to the owner (agent sessions cannot publish it).

## 2026-12-15 19:58 · T701 Domain: ReadingSession and the sessions merge rule
- Did: `ReadingSession` + `mergeSessions` (`packages/domain/lib/src/session.dart`); union by id, larger `(activeSeconds, endedAt)` wins, tombstone wins, ties broken on the remaining fields so the result never depends on argument order; sorted newest first.
- Verified: `session_test.dart` (200 random trials: commutative, associative, idempotent); `verify.sh --changed` OK.
- Decisions: the spec's file name `stats.dart` became several files (`session.dart`, then the tracker etc.): same exports.
- Next session should know: none.

## 2026-12-15 20:00 · T702 Domain: SessionTracker
- Did: `SessionTracker` + `SessionTrackerConfig` (`session_tracker.dart`): creation is input; 120 s idle credit then pause; background stops credit; a silence >= 30 min sets `ended` and freezes the row; < 5 s -> null; `snapshot` never mutates; out-of-order times are clamped.
- Verified: `session_tracker_test.dart` (19 cases with a fake clock: no timers, no `DateTime.now()`); `verify.sh --changed` OK.
- Decisions: `endedAt` is the last credited moment (not the time of the snapshot); `foreground()` counts as input. `position()` here only counts as input; the character samples come in T703.
- Next session should know: `snapshot`/`close` take no `lengths` yet (T703 adds it).

## 2026-12-15 20:02 · T703 Domain: ChapterLengths and charsRead
- Did: `ChapterLengths` (`charsBefore`, `total`, versioned varint `encode`/`decode` throwing `FormatException`); the tracker records one `(activeMs, anchor)` sample per second and `snapshot(now, lengths:)` / `close` compute `charsRead` with the 60 chars/s clamp; samples fold into a counter once lengths are known.
- Verified: `chapter_lengths_test.dart`, `session_tracker_test.dart` (smooth reading, jump clamp, backwards, late lengths = same total, pause bound); `verify.sh --changed` OK.
- Decisions: a move that wakes the tracker after a long gap is bounded by the credited 120 s (<= 7,200 chars), not zero; the first sample is kept as the start point.
- Next session should know: `snapshot` folds samples as a side effect (not observable); pass only a *complete* lengths table.

## 2026-12-15 20:04 · T704 Domain: reading speed and remaining time
- Did: `estimateSpeed` (book scope: last 10 qualifying sessions with >= 10 min; else global: last 20; else null), `ReadingSpeed`, `SpeedScope`, `remainingTime` (rounds up to whole minutes, null without speed, zero when nothing is left) in `reading_speed.dart`.
- Verified: `reading_speed_test.dart` (9 cases); `verify.sh --changed` OK.
- Decisions: none beyond the spec.
- Next session should know: the "based on N sessions" number is `ReadingSpeed.sessions`.

## 2026-12-15 20:06 · T705 Domain: day keys, streak, heatmap and the stats summary
- Did: `DayKey`, `computeStats` -> `StatsSummary` (streaks, week, books finished at >= 98 %, pages per hour over 30 days, 53-week heatmap with levels 0-4, time per book top 8), `heatmapLevel`, constants `standardPageChars`, `streakMinSeconds`, `finishedPercent` in `stats.dart`.
- Verified: `stats_test.dart` (18 cases: month/year ends, a missed day, today under the threshold, Monday week start incl. Sunday/Monday `now`, level edges 14:59/15:00, two devices on a day, deleted ignored, empty); `verify.sh --changed` OK.
- Decisions: the day of a session is `startedAt.toLocal()`; day arithmetic runs on UTC dates (DST-safe); the heatmap ends today (no future days).
- Next session should know: the test machine's zone has no DST; the logic does not depend on it, but only a DST zone would exercise the local conversion.

## 2026-12-15 20:09 · T706 Data: schema v4, SessionsRepo and ChapterLengthsRepo
- Did: schema v4 (device-local `book_chapter_lengths`), migration v3 -> v4, `schema_v4` dump + generated test + migration test; `SessionsRepo` (merge-on-save via `mergeSessions`, `emitOp` flag, `watchAll`/`watchBook`) and `ChapterLengthsRepo` (get / watchComplete / save; a complete save sets `books.charCount`, no op); wired into `AppDatabase.sessions` and `.chapterLengths`.
- Verified: `sessions_test.dart`, `schema_test.dart` (v4 created exactly; v3 rows kept), `database_test.dart` updated to 4 tables+1; `verify.sh --changed` OK.
- Decisions: the session row's `hlc` column holds `endedAt` ms until Phase 8 (like annotations); a corrupt lengths blob reads as "missing" so the scanner redoes it.
- Next session should know: `SessionsRepo.save` appends the *merged* row as the op, so a late smaller save repeats the larger row (harmless).

## 2026-12-15 20:14 · T707 App: chapter lengths scanner and providers
- Did: `ChapterLengthsScanner` (own document handle, lays a reflowable book out at 400x600 to learn the chapter count, resumable partial saves every 25 chapters, retry-then-zero per chapter, all-zero table without a text layer), providers `chapterLengthsProvider`, `scanChapterLengthsProvider`, `chapterScanEnabledProvider` / `chapterScanDelayProvider`; `ReaderBody` watches the scan while the reader is open (1 s after opening).
- Verified: `chapter_lengths_scanner_test.dart` (6 cases with a fake engine); `integration_test/chapter_lengths_test.dart` on Windows: P&P table scanned in **1.19 s**, the 569-char fixture PDF in 19 ms, and `chapterLength` of every sampled chapter is the same after laying out at 12 pt and 22 pt in a 320x520 page; `verify.sh --changed` OK (396 app tests).
- Decisions: the reader widget-test harness turns the scan off (`chapterScanEnabledProvider`) so fake-engine tests stay unchanged; integration tests run it for real.
- Next session should know: the emulator timings are still to record (T715); the scan has not been checked against the 30 s scroll frame budget yet (T715).

## 2026-12-15 20:21 · T708 App: SessionRecorder wired into the reader
- Did: `SessionRecorder` (owns a `SessionTracker`; input, position, lifecycle; local checkpoint every 30 s, op on background / end / every 5 min / leaving; a 30-min silence rolls over to a new session; one save queue keeps rows ordered) and `sessionRecorderProvider`, `clockProvider`, `sessionRecordingEnabledProvider`. `ReaderBody` wraps the reader in a translucent `Listener` (pointer down/move/hover/signal), counts keys in `_onKey`, and reports `state.position` per build (idempotent). `AppDatabase.deviceId()` and `newId()` added (so `app` needs no `uuid`).
- Verified: `session_recorder_test.dart` (8 cases, fake clock incl. 40-min break, late lengths, op counts), `session_recording_reader_test.dart` (scroll + 20 s + leave = one 65 s row); `verify.sh --changed` OK; existing `annotations_test` and `reader_test` integration tests still pass on Windows (selection and scrolling unaffected by the `Listener`).
- Decisions: any non-`resumed` lifecycle state counts as background (a desktop window that loses focus pauses the timer); the harness keeps recording off by default (`recordSessions:` parameter).
- Next session should know: ops are only emitted with `emitOp`; the sink is `NoOpSink` until Phase 8. Android emulator not yet run for this ticket (T714).

## 2026-12-15 20:24 · T709 Book detail: time remaining
- Did: `stats_providers.dart` (`sessionsProvider`, `bookSessionsProvider`, `readingSpeedProvider`, `bookRemainingProvider`), `stats_format.dart` (`formatDuration`, `remainingCaption`, `formatTotal`); the detail caption reads "X h Y min remaining · based on N reading session(s)" when an estimate exists, else the old line.
- Verified: `stats_providers_test.dart` (remaining arithmetic, not started, null cases, global fallback, end of book, formatting), two new detail widget tests; existing detail goldens unchanged; `verify.sh --changed` OK.
- Decisions: not-started books with a known speed show the whole-book estimate; shared `appTestOverrides` now stubs `sessionsProvider` and `chapterLengthsProvider` so detail tests stay off the database.
- Next session should know: the remaining time needs the chapter-lengths scan to have finished once (a few seconds after first opening a book); until then the old caption shows.

## 2026-12-15 20:33 · T710 Book detail: reading sessions sheet
- Did: `SessionsSheet` + `showBookSessions` (header with total active time and count; rows "Tue 15 Dec, 21:40 · 32 min · 14 pages", local time, newest first; empty "No sessions yet"); "Reading sessions" link row first in the detail's link list (key `detail.sessions`); `sessionWhen`, `sessionPages` helpers.
- Verified: `sessions_sheet_test.dart` (helpers, rows/total/order, empty, golden viewed), detail test opens the sheet; detail goldens regenerated for the extra row and viewed; `verify.sh --changed` OK.
- Decisions: pages = chars read / 1,500, one decimal under 10; a session with no measured characters shows time only.
- Next session should know: sessions of other devices appear automatically once Phase 8 merges them into `sessions`.

## 2026-12-15 20:36 · T711 design_system: HeatmapGrid and TimeBars
- Did: `HeatmapGrid` (one `CustomPaint`: 12x12 cells, radius 3, 3 gap, 7 rows Monday-first, month names above, five spec colours, scrolls sideways from the latest week, hover/tap shows the cell's tooltip under the grid; plain `HeatmapCell(date, level, tooltip)` so design_system needs no domain) and `TimeBars` (label + value over a `GradientProgressBar`, empty text); exported; gallery section in the example app.
- Verified: `heatmap_grid_test.dart`, `time_bars_test.dart` (colours, size, tooltip, empty, partial week, text scale 1.3, goldens `heatmap_grid.png` and `time_bars.png` viewed against VISUAL_SPEC 5.8); `verify.sh --changed` OK.
- Decisions: the spec file `docs/modules/design_system.md` (FINAL) was not edited: the two components are documented in `docs/modules/stats.md`; per-cell semantics would be 371 nodes, so the grid has one summary label (`semanticLabel`) instead.
- Next session should know: the "every component has a golden" test only checks names listed in design_system.md, so the new goldens are not enforced by it.

## 2026-12-15 20:39 · T712 Stats screen: tiles and providers
- Did: `statsSummaryProvider` (sessions of all devices + progress of every library entry + `clockProvider`); `StatsScreen` replaces the placeholder: top bar, four `StatTile`s (Day streak with "Longest N", Time this week, Books finished, Pages per hour with an em dash without data), 2 columns on a phone, 4 on desktop (max 1080), 16 dp gaps, rows as tall as their tallest tile, bottom padding from the shell.
- Verified: `stats_screen_test.dart` (numbers from a seeded week, new-install state, column counts and the 16 dp gap on phone and desktop); `verify.sh --changed` OK.
- Decisions: the summary is not recomputed at midnight (no timer: a pending timer would fail widget tests and the page is rebuilt on every visit); tiles carry captions ("Since Monday", "All time", "Last 30 days").
- Next session should know: heatmap and time-per-book tiles come in T713 below the grid.

## 2026-12-15 20:42 · T713 Stats screen: heatmap, time per book and goldens
- Did: Stats screen gains the wide **Last 12 months** panel (`HeatmapGrid`, "N days read", cell tooltips "Dec 15 · 40 min") and the **Time per book** panel (`TimeBars`, top 8, titles from the library, "Unknown book" for a book no longer listed), both in a `_Panel` with the StatTile look (surface, 2 dp line border, radius 12, tealDeep offset shadow, tokens only); `heatmapTooltip`, `monthsShort` helpers.
- Verified: `stats_screen_test.dart` (9 cases incl. tooltip on tap, order of books, unknown book); goldens `stats_phone`, `stats_desktop`, `stats_empty` viewed against VISUAL_SPEC 5.8; `verify.sh --changed` OK.
- Decisions: panels are stacked full-width on desktop too; the heatmap grid sits left-aligned when it is narrower than its panel (it scrolls sideways, latest week first, when it is wider).
- Next session should know: the golden crop shows a white background because the shell paints the ink background, not the screen.

## 2026-12-15 20:58 · T714 Phase 7 integration tests on Windows and the emulator
- Did: `integration_test/stats_test.dart` (a clock the test moves: session 1 = 30 + 110 + 120 (a 290 s gap credits only the 120 s idle limit) + 20 = **280 s** with chars read > 0; 40 min later session 2 = 5 scrolls 100 s apart + 20 = **520 s**; the book detail then reads "… remaining · based on 2 reading sessions"; the Stats page shows streak 1, "13 m" this week, a heatmap and 800 s in time per book); `integration_test/chapter_lengths_test.dart` finished for the emulator's generated books.
- Verified: both tests pass on **Windows** (`-d windows`) and the **emulator** (`-d emulator-5554`); `verify.sh --changed` OK. The detail line on Windows for P&P read "21 h 47 min remaining · based on 2 reading sessions" after ~13 min of scrolling.
- Decisions: the detail and Stats screens are reached through `GoRouter.push` / the nav (a `go` from inside the shell to the detail route duplicates the shell navigator's GlobalKey: a test-only way of navigating, the app itself uses `push`); a physical phone was attached during the run and was **not** used (the emulator was started instead: running tests on it would reinstall the app over the owner's).
- Fixed on the way: T713's `stats_screen_test.dart` had been left unformatted by a `sed` edit (`dart format app`), now formatted; verify must be run with its real exit code.
- Next session should know: the emulator is still running (started by this session, `emulator-5554`).

## 2026-12-15 21:07 · T715 Real books: scan cost, speed and no regression in scroll
- Did: `integration_test/scan_perf_test.dart` (profile: opens a real book, scrolls from the first page while the scan runs, reports first page, scan duration and the worst frame) and a 400-page-PDF scan timing in `chapter_lengths_test.dart`. No code change was needed: nothing was over budget.
- Measured (numbers):
  - **Scan time** (debug test build, background, includes the 5 ms yield per chapter): P&P EPUB **1.2 s** Windows / 0.13 s emulator (the emulator's EPUB is the 5-chapter generated one: no fixtures there); the fixture PDF 27 ms / 12 ms; a generated **400-page PDF 4.2 s Windows / 3.4 s emulator** (about 10 ms per page, half of it the yield).
  - **Profile build, scrolling while the scan runs** (`flutter drive --profile`): Windows EPUB first page 590 ms, scan done 1308 ms after the first tile (1 s of that is the start delay), 722 frames, **worst 3 ms**; PDF worst **5 ms**. Emulator EPUB worst **20 ms**, PDF **26 ms** (both under the 32 ms bound).
  - **30 s scroll test** (`scroll_perf_test.dart`, profile, scan and recorder active): Windows EPUB 5,124 frames, build p99 0.8 ms, raster p99 2.4 ms, **worst 5 ms**; PDF worst **7 ms**; tile cache stays under its 150 MB cap (149.9 / 148.3).
  - Open-to-first-page is not delayed by the scan: it starts 1 s after the reader opens (EPUB first page 590 ms profile).
  - Layout independence on real books: T707's test (P&P and the fixture PDF identical at 12 pt and 22 pt).
- Verified: `verify.sh --changed` OK; both tests pass on Windows and the emulator.
- Decisions: the 1 s start delay and 5 ms yield stay (no budget missed).
- Next session should know: a 300+ page real PDF is not among the fixtures; the 400-page one is generated text pages (a scanned/image PDF has no text layer and gets an all-zero table at once).

## 2026-12-15 · M7 gate (ticket 799)
- Gate: `bash scripts/verify.sh --full` OK (format, analyze, every package and app test, native C tests, fixtures, all Windows integration tests incl. `stats_test`, `chapter_lengths_test`); `flutter build windows` OK; `flutter build apk --debug` OK; `flutter test integration_test -d emulator-5554` OK (16 passed, 12 skipped profile-only/SAF tests); `flutter build apk --release` OK (105.6 MB).
- Phase 7 numbers: 15 tickets (701-715). New: domain `ReadingSession`, `mergeSessions`, `SessionTracker`, `ChapterLengths`, `estimateSpeed`, `remainingTime`, `computeStats`; data schema v4 + `SessionsRepo` + `ChapterLengthsRepo`; design_system `HeatmapGrid`, `TimeBars`; app `ChapterLengthsScanner`, `SessionRecorder`, Stats screen, detail "remaining" line and "Reading sessions" sheet.
- Slow/flaky: nothing flaky seen. Scan costs are in T715 (P&P 1.2 s, 400-page PDF 4 s, in the background; worst frame while it runs 3-5 ms Windows, 20-26 ms emulator).
- One slip fixed on the way: T713 was committed with an unformatted test file because the commit step used a pipe that hid verify's failure; T714 re-formatted it.
- Waiting for the owner's M7 acceptance (OWNER_TODO). The emulator the session started was shut down after the gate. A phone was attached the whole time and was not touched.

## 2026-12-15 · M7 accepted
- Owner tried the stats flow (laptop and phone) and accepted M7 with no changes.
- `features.json`: **F-STA-01..03 `passes: true`** (sessions with the 2 min idle pause proven by fake-clock unit tests, the recorder widget test and `stats_test` on Windows and the emulator; the detail's "X h Y min remaining · based on N reading sessions"; the Stats page on both devices).
- Gate results: see "M7 gate". `CURRENT_PHASE` -> 8. No evaluator review at M7 (M5 and M10 only).
- Publishing the branch is left to the owner (agent sessions cannot push).

## 2026-12-16 · Polish pass before sync: plan and tickets (716-752)
- Owner asked for: reader UX (auto-scroll, back option, right click = next page), delete/remove options, more stats and visualisations. A Sonnet subagent surveyed the code and wrote `harness/proposals/716-reader-delete-stats-plan.md` (current state with file:line, items, risks).
- Owner decisions (chat): approve all additive FINAL-contract edits (reader.md controller/navigation, data.md/library.md `BooksRepo.remove` + indexer tombstone rule + progress percents stream, stats.md addendum), approve new feature ids, "delete a book" = library tombstone (user file untouched; notes/vocab/sessions kept unless 'also delete'), allow the `wakelock_plus` dependency (vet it first, note it in the ticket), number the work in the free range 716-798.
- Tickets: A reader navigation 716-722 (M7a), B delete and undo 723-732 (M7b), C auto-scroll 733-740 (M7c), D stats 741-752 (M7d). Each chunk ends with a milestone ticket (gate + owner check). Features F-RDR-07/08/09, F-LIB-07, F-ANN-05, F-STA-04/05 added to `features.json` as `passes:false`.
- `CURRENT_PHASE` stays 8 (sync). This polish pass runs first, at the owner's request; the Phase 8 chat should check tickets 716-752 are done or consciously deferred (738 paged auto-advance is optional).
- Next session should know: work the tickets in order, test-first, `verify.sh --changed` with its real exit code before each commit.

## 2026-12-16 00:37 · T716 Reader tap rules as a pure function
- Did: `reader/reader_tap.dart` `readerTapAction(kind, x, width, hasSelection, shiftHeld, onAnnotation, onVocabWord)` returns one of seven `ReaderTapAction`s; `reader_screen.dart`'s `onTapUp` now only gathers inputs and switches on the result. Behaviour unchanged (`kind` is passed but not used until T717).
- Verified: `reader_tap_test.dart` (thirds and their edges, selection beats everything, Shift needs a selection, highlight beats vocab beats thirds, all device kinds equal); all 64 existing reader tests pass untouched.
- Decisions: none.
- Next session should know: T717 adds the mouse rules inside this function and the secondary-button handlers.

## 2026-12-16 00:44 · T717 Mouse navigation: right click next page
- Did: mouse rules in `readerTapAction` (a left click on the middle third toggles the chrome; the side thirds do nothing for a mouse) and `readerMouseButtonAction` (right = next page, Shift+right = previous, Back button = previous, Forward = next). `reader_screen.dart`: `onSecondaryTapUp` (mouse only) and a `Listener` for the Back/Forward buttons around the page layer. Touch, stylus and trackpad keep the thirds.
- Verified: `reader_tap_test.dart` (8 cases) and `reader_mouse_test.dart` (6 widget tests with real `TestPointer` mouse events: right click next / Shift previous in paged mode, Back/Forward, left-click chrome toggling, scroll-mode right click, touch thirds, header title); the whole reader, annotations and dictionary suites (210 tests); `verify.sh --changed` OK.
- Decisions: **deviation from the plan's Q7 default** ("left click toggles chrome anywhere"): the first version did that and broke the double-click-to-look-up tests, because the first click opened the header over the word and the second click landed on it. A mouse's side thirds therefore do nothing and only the middle third toggles the chrome (T720 adds hover-reveal of the header on desktop, so the × stays reachable). Right click acts on release and never clears a selection.
- Next session should know: T719 will make the Back button jump back when a trail exists. Owner to try a touchpad two-finger tap (may arrive as a secondary click) at the M7a check.

## 2026-12-16 01:09 · T718 Jump trail in ReaderController
- Did: `ReaderController` keeps a jump trail: `goTo` pushes the position it leaves when the jump is long (another chapter/page, or more than 3,000 chars = two standard pages), `goBack()` pops without pushing, `canGoBack`, `ReaderState.trailDepth`; cap 20, no duplicates of the last entry. Additive note in `docs/modules/reader.md` (owner-approved).
- Verified: `jump_trail_test.dart` (7 cases: chapter jump and back, small hop ignored, long same-chapter hop, reverse order and empty pop, no duplicate, cap, search highlight dropped); `verify.sh --changed` OK.
- Decisions: the threshold is in characters so it needs no layout and is sync; the callers (TOC, search, go-to, notes, Vault) all go through `goTo`, so they push without changes.
- Next session should know: a widget test that ends with a pending position save (1 s timer) hangs on teardown in this harness; end such tests with `await h.settle(tester, rounds: 30)`. A hung `flutter_tester` holds `sqlite3.dll` and breaks the next `flutter test` (kill only the stale process).

## 2026-12-16 01:15 · T719 Back-to-where-you-were chip
- Did: `reader/jump_back_chip.dart` (`JumpBackChip`, reader-theme surface pill with an arrow, no teal/gradient) and its wiring in `ReaderBody`: the chip fades in when a jump adds to the trail, stays 8 s (`jumpBackChipLifetime`), hides when the trail empties or the chrome/sheet is up; tap, **Alt+Left**, the mouse **Back button** (when a trail exists, else previous page) and a **Back** action first in the reader sheet all call `goBack()`.
- Verified: `jump_back_chip_test.dart` (6 widget tests + 2 goldens `jump_back_chip_ink/paper.png`, viewed); `verify.sh --changed` OK.
- Decisions: the chip hides while the sheet is visible (its Back action takes over) so it never overlaps; the auto-hide does not drop the trail, so Alt+Left and the sheet still work afterwards. The plan's "hide on scrolling past a screen" was left out (8 s is enough).
- Next session should know: the trail is per reader session (controller lifetime), not saved.

## 2026-12-16 01:32 · T720 Reader header: hover reveal and progress caption
- Did: `ReaderHeader.caption` under the title ("34 % · 2 h 10 min left", "34 %" without an estimate; `readerProgressCaption` in `stats_format.dart`, fed by `bookProgressProvider` and `bookRemainingProvider`); desktop hover reveal: while a **mouse** is over the top band (56 dp + safe area) the header shows and its × / A work, without a click (touch hover is ignored). The DESIGN 6.5 icons are unchanged (title, A, ×).
- Verified: `reader_header_extras_test.dart` (caption formats, header shows the caption, mouse hover reveals and hides, touch does not, goldens `reader_header_caption_ink/paper.png` viewed); existing header goldens unchanged; `verify.sh --changed` OK.
- Decisions: the caption uses the *saved* progress (1 s debounce) so it can lag a second behind the page; the hover state updates from the reader's existing pointer `Listener`, so no overlay blocks taps on the top band. If the mouse leaves the window while over the band the header stays until it moves again.
- Next session should know: none.
- Fix on the way: the caption's providers (`bookProgressProvider`, `bookRemainingProvider`) are drift streams; watching them in the reader made `notes_test` hang at teardown (a stream's zero-timer never fires in a widget test's fake clock). They are behind `readerCaptionEnabledProvider` (true in the app; the harness's `pump(captions: false)` default turns it off, `captions: true` in the header tests).

## 2026-12-16 01:37 · T721 Keyboard additions and shortcuts list
- Did: new keys in the reader: **Home / End** (`goToPercent(0/1)`, so they feed the jump trail), **+ / -** (also `=` and the numpad keys; step the text size along `readerSizeSteps`, reflowable books only), **Ctrl+T** (contents). `reader/reader_shortcuts.dart` is the list (14 entries incl. the mouse ones); Settings gets a **Reading** group (`ReadingSettingsGroup`, a `surface` card listing them).
- Verified: `reader_shortcuts_test.dart` (End/Home, +/- steps, Ctrl+T opens the TocSheet, the Settings list shows every entry); `verify.sh --changed` OK.
- Decisions: `+` is matched as `add`, `equal` (the unshifted key on most layouts) or numpad add; two presses in the same frame count once (the second reads the pre-relayout size), a held key repeats a frame apart so it steps normally. The list is a hand-kept const next to the test that presses the keys.
- Next session should know: none.
- Goldens: `settings_phone.png` and `settings_desktop.png` regenerated for the new Reading group (viewed).

## 2026-12-16 · T722: Milestone A gate (reader navigation)
- Did: chunk A gate: `bash scripts/verify.sh --full` OK on Windows (format, analyze, all package and app tests, native C tests, every Windows integration test).
- Verified: gate green. The emulator run, `flutter build` and the owner's hands-on check are **batched at the end of chunk D (752)** so the owner is not stopped four times; F-RDR-07 and F-RDR-08 stay `passes:false` until then.
- Decisions: owner-check items for A are collected in OWNER_TODO: right click next / Shift+right previous / Back button on a mouse and a touchpad; left click middle toggles the menu; after a TOC jump the "Back to where you were" chip, Alt+Left and the mouse Back button; hover the top edge to reveal the header; the caption "34 % · 2 h 10 min left"; Home/End/+/-/Ctrl+T; Settings > Reading shortcuts list.
- Next session should know: chunk B starts at T723.

## 2026-12-16 01:56 · T723 Undo window, snackbar and confirm sheet
- Did: `app/lib/features/common/`: `pending_deletes.dart` (`pendingDeletesProvider`: ids hidden for an undo window of `undoWindowProvider` = 5 s; `schedule(id, commit)`, `undo(id)`, `commitAll()`; commits on timeout, on app inactive/hidden/paused/detached and when the container is disposed; a failing write un-hides the id and is reported with `FlutterError.reportError`), `undo_snackbar.dart` (`deleteWithUndo(context, ref, id:, message:, commit:, bottomInset:)`: floating `surface2` bar with a teal-light Undo), `confirm_sheet.dart` (`showConfirmSheet(... optionLabel:)` returns `ConfirmResult?`: phone = `BottomSheetSurface` sheet, width >= 600 = centred 420 dp card; optional unchecked checkbox). App-level, tokens only: no design_system contract change.
- Verified: `pending_deletes_test.dart` (7: hidden at once and written once, Undo writes nothing, independent windows, commitAll, dispose commits, duplicate id, failing write) and `undo_confirm_test.dart` (5 widget tests + goldens `confirm_phone`, `confirm_desktop`, `undo_snackbar`, viewed); `verify.sh --changed` OK.
- Decisions: nothing is written to the database during the window, so no op is emitted and Undo needs no repo "restore". Killing the app inside the 5 s loses the delete (the item is still there). `fake_async` is not a direct dependency, so the timer tests use `testWidgets` + `pump`.
- Next session should know: every list that can delete must filter on `pendingDeletesProvider` (T724+).

## 2026-12-16 02:03 · T724 Delete highlights, notes and bookmarks with undo
- Did: deleting highlights, notes and bookmarks with Undo everywhere they are listed. `annotations/annotation_delete.dart` (`deleteAnnotationWithUndo`, `deleteAllAnnotations` with a confirm sheet); `chapterAnnotationsProvider`, `bookAnnotationsProvider` and the Vault's `allAnnotationsProvider` drop ids in `pendingDeletesProvider`, so a highlight vanishes from the page and every list at once; reader toolbar Delete and the sheet's Bookmark / Remove bookmark use it (snackbar); the Notes sheet (reader and book detail) gets a trash button per row, an inline `UndoBanner` (a snackbar would sit behind the sheet's scrim) and "Delete all highlights, notes and bookmarks" (confirm, no undo); the Vault Notes list gets a trash button per row (snackbar lifted 172 dp on a phone). New `common/undo_banner.dart` and `lastDeletedProvider`.
- Exporter fix: a book with no annotations left but an existing `Books/<title>.md` is now rewritten (empty) instead of left with the deleted quotes (`exportAll` still writes nothing for a book that never had a file).
- Verified: `annotation_delete_test.dart` (5: row hidden / Undo back / nothing written, tombstone after the window, Delete all cancel + confirm, bookmark undo, no trash without callbacks), `notes_delete_test.dart` (Vault provider hides and restores), `exporter_test` new case; Vault notes goldens regenerated for the trash icons (viewed); `verify.sh --changed` OK.
- Decisions: trash buttons, not swipe, on the annotation lists (a swipe-away of a row that a provider then filters is fragile); after a bookmark removal the reader sheet's label updates when the chrome is shown next.
- Next session should know: T725 does the same for vocabulary (`allVocabProvider`, the Words swipe and the detail sheet).
- Existing tests updated for the deferred delete: `bookmark_test` (two) and `toolbar_test` now check the item is hidden at once and pump past the 5 s window before checking the database.

## 2026-12-16 02:06 · T725 Vocab delete with undo
- Did: vocabulary delete with Undo. `vault/vocab_delete.dart` (`deleteVocabWithUndo`); the Words swipe and the detail sheet's Remove use it (snackbar `"Moot" removed · Undo`, lifted 172 dp on a phone; the detail sheet closes first); `allVocabProvider` and the Words list drop ids in `pendingDeletesProvider` (the old local `_swiped` set is gone); the tombstone is written after the 5 s window. The lookup popup's Save/Remove toggle stays immediate (saving again is its undo).
- Verified: `vault_screen_test` (Remove in detail and swipe now check "hidden, still in the database inside the window, gone after it"; new: Undo after a swipe brings the card back and writes nothing); the full vault and dictionary suites (133 tests); `verify.sh --changed` OK. The exporter's rule that drops a word's note when its last card goes is unchanged and still covered by `vocab_exporter` tests.
- Decisions: none.
- Next session should know: none.

## 2026-12-16 02:09 · T726 Delete reading sessions
- Did: reading sessions can be deleted. `stats/session_delete.dart` (`deleteSessionWithUndo` writes `save(s.copyWith(deleted: true))` after the window; `deleteAllSessions` asks first with the count and total time and has no undo); `SessionsSheet` gets a trash button per row, an inline `UndoBanner` and "Delete all sessions of this book"; `sessionsProvider` and `bookSessionsProvider` drop pending ids, so the total, the time remaining and every stat recompute at once. `docs/modules/stats.md` amended (owner-approved: sessions may now be deleted by the owner).
- Verified: `session_delete_test.dart` (3: one row hidden / total drops / Undo writes nothing; tombstone written after the window and `sessionsProvider` follows; Delete all cancel and confirm), a data test that a tombstone survives a later *larger* save of the same id (`packages/data/test/sessions_test.dart`); `verify.sh --changed` OK.
- Decisions: the plan's "the session the recorder owns is not deletable" is not needed: the sheet is opened from the book detail (the reader is closed), and a session another device is still extending is covered by tombstone-wins.
- Next session should know: a deleted session cannot come back after the 5 s window; Phase 8 sync relies on that rule.

## 2026-12-16 02:12 · T727 Data: BooksRepo.remove and the indexer tombstone rule
- Did: `BooksRepo.remove(bookId, {alsoNotes})` (additive to the FINAL contract, owner-approved): tombstones the `books` row, its collection and tag links, drops `layout_cache` and chapter-length rows, emits the ops; `alsoNotes` also tombstones its annotations and sessions (`DriftBooksRepo.attach` wires the two repos from `AppDatabase`). Indexer rule: `upsertIndexed` returns a tombstoned row unchanged, `touchFile` no longer sets `deleted=false`, neither emits an op for it; only `ensureOpened` un-tombstones (library_impl.dart). Addenda in data.md and library.md.
- Verified: library_test `remove (T727)` group (6: leaves the library keeping notes; alsoNotes; rescan does not revive; ensureOpened revives; derived rows dropped; unknown id no-op); data package 63 tests pass; `verify.sh --changed` OK.
- Decisions: progress, `book_files` and the picked copy's row stay, so reopening resumes where the reader was; the Android picker-copy file is deleted by the app layer in T728.
- Next session should know: sync (Phase 8) must treat `books.deleted=true` as a tombstone that wins over an indexer upsert on another device.

## 2026-12-16 02:33 · T728 App: Remove from library
- Did: Remove from library. A "Remove from library" row at the bottom of the book's organise sheet (the cover long-press / right-click menu and the detail `…` open the same sheet). `library/book_remove.dart` `removeBookWithUndo`: confirm sheet ("Remove "Title" from your library? Your file stays where it is. Your highlights, notes, vocabulary and reading history are kept." plus "This also deletes the app's private copy of the file." for a picked copy), an unchecked "Also delete its highlights, notes and reading history", then `deleteWithUndo` (snackbar `"Title" removed · Undo`, lifted 172 dp on a phone). On commit: `BooksRepo.remove(id, alsoNotes:)`, then the picked copy is deleted off the UI isolate. `libraryEntriesProvider` and `recentBooksProvider` drop pending ids, so Library, Home, the Continue pill, Vault and Stats lose the book at once; an open book detail page leaves when its book is removed.
- Only a file inside `<appSupport>/books` (`isAppCopy`) is ever deleted; a file in a watched folder or the Windows file is never touched.
- Verified: `book_remove_test.dart` (7: confirm text and Cancel; hidden at once and written after the window with notes kept; Undo writes nothing; picked copy deleted and the owner file kept; also-delete tombstones the notes; last book gives an empty library at 1000 dp; `isAppCopy`), `book_detail_test` (leaves the page when removed), library/home/shell suites; `verify.sh --changed` OK.
- Decisions: the undo window covers the DB write and the file deletion (nothing happens before it ends). Test teardown must unmount and pump 1 s before closing a drift db (stream cancels use a timer).
- Owner check (batched to T752): after Remove on the phone the book's file is still in Files; the picked copy is gone only for books opened with the picker.

## 2026-12-16 02:40 · T729 Folders, collections and tags: confirm and undo
- Did: nothing among folders, collections and tags goes without a confirm or an Undo. Folders sheet: the trash asks "Stop watching "X"?" (its books stay as "not on this device", files untouched) with an unchecked "Also remove its N books from the library" (hidden when the folder has none); `LibraryActions.booksIn` and `removeRoot(root, {alsoBooks})` (the books go through `BooksRepo.remove`; no undo, the confirm is the guard). Collections sheet: delete uses the undo window with an inline `UndoBanner`; the sheet now also has a Tags section (list, delete with the same Undo); `OrganiseActions.deleteTag`; `collectionsProvider` and `tagsProvider` drop pending ids; deleting the collection/tag that is the active Library filter clears the filter.
- Fixed on the way: `_FoldersSheet` watched `watchedRootsProvider` through the opener's ref, so it could not rebuild when the list changed; it now uses the sheet's own ref.
- Verified: `folder_collection_remove_test.dart` (5: collection hide/Undo/write, tag hide/Undo/write, folder Cancel, confirm with and without the option, no option for an empty folder), `library_providers_test` (alsoBooks removes only that folder's books; booksIn counts), `verify.sh --changed` OK.
- Decisions: removing a folder with "also remove its books" tombstones them, and a tombstone is only cleared by opening the file again (T727 rule), so re-adding the same folder later does not bring those books back by itself. Say so in the owner notes; if the owner wants "Add again" to revive, that is a follow-up.
- Existing `organise_test` collection-delete case now waits out the undo window before checking the repo.

## 2026-12-16 02:44 · T730 Stats stay consistent after removals
- Did: removing a book no longer rewrites history. Two additive streams (documented in data.md): `ProgressRepo.watchAllPercents()` and `BooksRepo.watchTitles()` (both include removed books). App: `progressPercentsProvider` feeds `statsSummaryProvider`'s finished count (it used to read the live library entries, so a removed finished book would have dropped out of "Books finished"); `allBookTitlesProvider` names removed books in Time per book on Stats (library entries still win, so a title edit shows). `appTestOverrides` stubs both for widget tests.
- Verified: data `library_test` (percents and titles survive a removal); `removed_books_stats_test.dart` (a finished, removed book: finished count stays 1, title still known, session kept; the library is empty); the stats suite (40 tests); `verify.sh --changed` OK.
- Decisions: "also delete its reading history" deletes sessions but keeps the progress row, so a finished book still counts as finished. A plain provider test that touches `pendingDeletesProvider` must call `TestWidgetsFlutterBinding.ensureInitialized()`.

## 2026-12-16 02:50 · T731 Integration tests for delete and undo
- Did: `integration_test/delete_test.dart` (real database, real indexer, generated library of 3 EPUBs): remove a book through the organise sheet and confirm; it is hidden at once with the `"Title" removed` snackbar; Undo brings it back and writes nothing; remove again, wait out the undo window, the tombstone is written; a `rescanAll` does not revive it; the file on disk is still there; a highlight and a reading session deleted through `pendingDeletesProvider` are gone from the database after the window.
- Verified: passes on Windows (`flutter test integration_test/delete_test.dart -d windows`, 23 s). The emulator run is batched into T752 with the other new integration tests (the emulator is off; the phone is never used for tests).
- Decisions: the highlight and session deletes use the pending-deletes provider directly (the same commit path the widgets use); their UI is covered by widget tests (T724, T726). The test waits for the organise sheet to finish sliding in before tapping the Remove row, which is below the fold on a short window.

## 2026-12-16 03:03 · T732 Milestone B: delete and undo (gate)
- Gate (chunk B): `bash scripts/verify.sh --full` passed on Windows, including the new `delete_test.dart` integration test. The emulator run of `delete_test.dart`, the builds and the owner check are batched into T752 (one combined checklist for A to D, see `harness/reviews/OWNER_TODO.md` section B).
- Not flipped yet: F-ANN-05 (delete with undo), F-LIB-07 (remove from library) stay `passes:false` until the owner has accepted at T752.
- Decisions: books removed together with their folder stay removed until the file is opened again (T727 rule); an "Add again" action is a possible follow-up if the owner wants one.

## 2026-12-16 03:07 · T733 AutoScrollState (pure)
- Did: `reader/auto_scroll.dart`: `AutoScrollState`, a pure immutable value with every method taking the current monotonic time and returning the next state. Rules: 7 speed steps (0.25, 0.5, 0.75, 1, 1.5, 2, 3x, default 1x, clamped); `pointerDown`/`pointerUp` (paused while down, resumes 1.5 s after release), `nudge` for wheel and keys (paused 1.5 s), `setHeld` for the chrome or a sheet (paused until closed, then the 1.5 s delay; opening and closing count as input), `reachedEnd` stops with `AutoScrollStop.endOfBook`, `tick` stops after 10 minutes without real input (`idleStop`, `AutoScrollStop.idle`); auto-scroll's own movement is not input. `autoScrollPixelsPerSecond` = multiplier x font px x line height / 2 (one line per two seconds at 1x).
- Verified: `auto_scroll_test.dart` (24 table tests, each rule, fake time as plain Durations); analyze clean.
- Decisions: "Match my pace" (a preset from `estimateSpeed`) is not part of this pass: it needs chars per line to turn chars/s into pixels; the seven steps cover the need. Say so if the owner wants it.
- Next session should know: T734 drives this from a `Ticker` in `ScrollReaderView`; the view owns the clock (`Stopwatch`/ticker elapsed) and calls `tick` every frame.

## 2026-12-16 03:13 · T734 Auto-scroll in the scroll view
- Did: auto-scroll in the scroll view. `reader/auto_scroll_controller.dart`: `autoScrollProvider(bookId)` (`AutoScrollController`: start/stop/toggle/faster/slower/setStep, pointer bookkeeping so two fingers are one hold, `nudge`, `setHeld`, `tick`, `reachedEnd`) and `autoScrollNowProvider` (a monotonic clock tests replace). `ScrollReaderViewState` runs a `Ticker` only while auto-scroll runs: `jumpTo(pixels + v * dt)`, reports the position every 500 ms (the 150 ms scroll debounce never fires while it moves), stops at `maxScrollExtent`. `ReaderNavigation.canAutoScroll` (additive; the paged view returns false). `ReaderBody` feeds pointer down/up/cancel, wheel and key input, and holds while the chrome or a selection is open. Additive note in reader.md.
- Verified: `auto_scroll_view_test.dart` (9: speed proportional to time at 1x and 1.5x; no movement unstarted or stopped; a touch pauses and it resumes 1.5 s after release; wheel and keys pause 1.5 s; holds while the chrome is open; position follows; stops at the end of the book; 10-minute idle stop; two fingers are one hold).
- Fixed on the way (found by these tests): the providers I made in T724-T730 called `ref.watch(pendingDeletesProvider)` after an `await`, which throws `UnmountedRefException` if the provider is disposed meanwhile (leaving a screen while loading). It is now read before the await in all of them (annotations, library entries, collections, tags, recent books, sessions, Vault).
- Decisions: hover is not input (a mouse resting on the window does not keep a forgotten auto-scroll alive); a tap in the middle (chrome) holds it, which is the same as the plan's "hold while chrome open".

## 2026-12-16 03:19 · T735 Auto-scroll HUD, sheet action and shortcuts
- Did: auto-scroll controls. `reader/auto_scroll_hud.dart` (`AutoScrollHud`: `[-]  speed word  [+]  [stop]` in a pill of the reader's own theme, no teal, no gradient; words Very slow, Slow, Relaxed, Normal, Brisk, Fast, Very fast). `ReaderBody`: the sheet action "Auto-scroll" / "Stop auto-scroll" (only when the view can scroll by itself; starting closes the chrome), Ctrl+Space toggles, while it runs Up/Down change the speed and Esc stops it (instead of their usual meanings, and without counting as the pause-input), the HUD fades after 3 s and returns on a mouse move or a tap, the jump-back chip moves up while the HUD shows. The speed is saved under the plain settings key `reader.autoScroll` (not in `ReaderPrefs`) and loaded when a reader opens. `reader_shortcuts.dart` lists the new keys (Settings > Reading).
- Verified: `auto_scroll_hud_test.dart` (8: the sheet action starts it, closes the chrome and shows the HUD; HUD faster/slower/stop; Ctrl+Space, Up/Down, Esc; fades after 3 s and returns on a mouse move; the speed is remembered across readers; no action and no Ctrl+Space in paged mode; goldens `auto_scroll_hud_ink/paper`, viewed); `verify.sh --changed` OK.
- Decisions: the speed is one setting for all books. The paged view ignores auto-scroll until T738.
- Settings goldens `settings_phone/desktop` regenerated for the three new shortcut lines (viewed).

## 2026-12-16 03:22 · T736 Keep the screen awake while auto-scrolling
- DEPENDENCY ADDED: `wakelock_plus ^1.8.2` in `app/pubspec.yaml` (owner approved the dependency). Vetting (`dependency-vetting` skill), upstream to registry: the GitHub repo `fluttercommunity/wakelock_plus` (BSD-3-Clause, not archived, last push 2026-10-22) documents the install as the pub.dev package of the same name and the import `package:wakelock_plus/wakelock_plus.dart`; pub.dev lists version 1.8.2 (published 2026-10-22, the current release), its `repository` field points back to that repo, publisher `fluttercommunity.dev` (verified publisher), 160 pub points, supports Android and Windows. Transitive packages added with it: `wakelock_plus_platform_interface`, `package_info_plus` (+ its platform interface), `win32`, `xml`, `petitparser`. Nothing mismatched. Needs Flutter 3.44+ (3.50.3 here).
- Did: `ScreenAwake` interface (`hold(bool)`, never throws), `WakelockScreenAwake` (the plugin), `screenAwakeProvider`. `AutoScrollController` holds the screen awake while auto-scroll runs and the app is in front; releases it on stop, end of book, idle stop, a background app (AppLifecycle) and when the reader closes (provider dispose). A pause for a touch or an open sheet keeps it on.
- Verified: `screen_awake_test.dart` (6, fake `ScreenAwake`: on at start, off at stop, pauses and speed changes make no call, end of book and idle stop release, background and resume, dispose releases, no call when never started); `verify.sh --changed` OK. Android keep-awake on the emulator and `flutter build windows` with the plugin are checked in T752.
- Decisions: the screen is held for the whole run, not only while moving (a pause is short and the wake-lock flapping would be worse).

## 2026-12-16 03:27 · T737 Auto-scroll, sessions and frame budget
- Did: decision Q6 recorded and tested: auto-scroll counts as reading, bounded by its own 10-minute no-input stop; no `SessionTracker` change. `auto_scroll_session_test.dart` (fake clock, pure: `AutoScrollState` + `SessionTracker`): a forgotten auto-scroll is credited 600 s of movement plus the tracker's 120 s idle limit and then nothing (719 s over a 90-minute run); an input every 5 minutes keeps it and the credit going for 30 minutes; stopping it ends credit after the idle limit.
- Frame budget: new `integration_test/autoscroll_perf_test.dart`, 30 s of auto-scroll at 3x (the fastest step) in a PROFILE build on Windows: EPUB 5,027 frames, worst frame 1 ms, tile cache max 21.7 MB of 150 MB, reached chapter 1 offset 1037; PDF 5,089 frames, worst 3 ms, tile cache max 24.7 MB of 150 MB. Budget (32 ms, cache under cap) met with a large margin. Android emulator profile run is batched into T752.
- Decisions: none beyond Q6.

## 2026-12-16 03:30 · T739 Auto-scroll integration tests
- T738 (paged-mode auto-advance) is DEFERRED, not done: the plan marks it optional and says to defer it; the owner reads in scroll mode. The paged view reports `canAutoScroll = false`, so nothing happens there (the sheet action is hidden, Ctrl+Space does nothing). The ticket status is `deferred` with the reason. Revisit on request.
- Did (T739): `integration_test/autoscroll_test.dart` on a real book with the real app: Ctrl+Space starts it (Windows; the controller on Android), the HUD appears, the page moves on its own (30 px within the wait), a touch pauses it and it resumes after release, the HUD (brought back by a mouse move, as after its 3 s fade) changes the speed and stops it, and the screen then stays put.
- Verified: passes on Windows (15 s). The emulator run is batched into T752.

## 2026-12-16 08:34 · T740 Milestone C: auto-scroll (gate)
Milestone C gate (auto-scroll). `verify.sh --full` on Windows: format, analyze, unit and widget tests, packages, and the Windows integration tests passed except `annotations_test`, which failed on a Windows sharing violation when its own poll read the exported notes file while the app rewrote it. Fixed in the test (the poll retries on `FileSystemException`), and the test then passed alone (auto-sync file in about 1 s). The first attempt of the gate was stopped by the system for low memory; it was rerun and finished.
Delivered in chunk C: Auto-scroll for scroll mode (sheet action, Ctrl+Space, Up/Down speed, Esc, 7 speeds, pause on touch and resume after 1.5 s, hold while the menu is open, stops at the end of the book and after 10 minutes without input), the speed pill, the screen stays awake while it runs (`wakelock_plus`, vetted), session credit rules and frame budget (Windows profile run: worst frame 1-3 ms, tile cache about 22-25 of 150 MB).
T738 (paged-mode auto-advance) is deferred: optional in the plan, the paged view reports `canAutoScroll = false`.
Batched into T752 (as agreed with the owner): emulator run of `autoscroll_test` and the profile perf test, the Android keep-awake check, `flutter build windows` / `apk`, and the owner checklist (section C in OWNER_TODO). F-RDR-09 is not flipped yet.

## 2026-12-16 08:35 · T741 Domain: aggregateSessions and StatsDetail
New `packages/domain/lib/src/stats_detail.dart`: `aggregateSessions` -> `StatsDetail` (days, months, hour-of-day split by wall time, weekdays with averages, weekly pace trend, records: totals, words, pages, best day, longest/average session, words per minute, goal days). `StatsSummary`/`computeStats` untouched; additive "Extra stats" addendum in stats.md.
Tests (`stats_detail_test.dart`, 23): empty and tombstones, day/month/year-end buckets, DST days, midnight (start-day rule, hours split), weekday occurrences, Monday weeks, agreement with the `computeStats` heatmap, and 20,000 sessions in about 3-4 ms (budget 20 ms).
Finding: a time-zone offset lookup is about 7 us on Windows (20k sessions = 150 ms with per-session lookups), so the offset is looked up at both ends of each week and reused where they agree; the first version was 67-75 ms.

## 2026-12-16 08:35 · T742 design_system: BarChart and SegmentedChips
New design_system components `BarChart` (brand-gradient vertical bars on a `line` baseline, optional top gridline label, axis labels every Nth bar, hover or tap tooltip under the chart, caption, empty text) and `SegmentedChips<T>` (48 dp hit area, selected tint), tokens only. Component tests (tap, hover, empty, one bar, 24 bars, long labels at text scale 1.3, semantics) and goldens `bar_chart`, `bar_chart_24h`, `segmented_chips` viewed; gallery entry and gallery test; addendum in design_system.md.

## 2026-12-16 08:39 · T743 Reading time panel (Week / Month / Year)
Stats screen: a "Reading time" panel with a Week / Month / Year toggle (`SegmentedChips`) over a `BarChart`: 7 days (weekday initials), 30 days (day numbers every 5th), 12 months; the caption gives the period and its total, the top gridline names the largest bar, hover/tap shows "Tue 9 Dec · 42 min" or "Dec 2026 · 1 h 10 min"; an empty period says so. New `statsDetailProvider` (one `aggregateSessions` pass over the same sessions) and `readingRangeProvider`; `_Panel` became the shared `StatsPanel` (`stats_panel.dart`). Screen tests (toggle, tooltips, empty) and the phone/desktop/empty goldens regenerated and viewed (the layout pass in T751 refreshes them again).

## 2026-12-16 08:42 · T744 Records tiles
Stats screen: a "Records" section of eight tiles from the new detail provider: total time read (and days), words read (about, chars / 6), pages read (chars / 1,500), sessions, average and longest session, best day (with its date), words per minute. Hidden on a new install. Counts format as 842 / 1,240 / 12.4k / 1.2M. Tests with fixed sessions check every figure; older tests were scoped to their own panel because new panels repeat some values.

## 2026-12-16 08:44 · T745 Time of day and weekday panel
Stats screen: a "When you read" panel with a toggle: Hour of day (24 bars, caption "Mostly in the morning/afternoon/evening/night" from the busiest hour, tooltip "09:00 · 1 h 25 min") and Weekday (average active time per such day since the first reading day, "Most on Mondays", tooltip "Mondays · 4 min on average"). The hour split and DST/midnight rules are the T741 domain tests; screen tests check the caption, tooltips, the toggle and the empty state. The panel is shown in the stats goldens once T751 makes them tall enough.

## 2026-12-16 08:47 · T746 LineChart and pace trend
New design_system `LineChart` (teal gradient stroke with a dot per value, baseline and top gridline, axis labels, hover/tap tooltip, a missing value leaves a gap, a lone value is a dot, empty text); tests (tap, hover, empty, single point, all gaps, zeros, text scale 1.3) and goldens `line_chart` and `line_chart_26w` viewed; gallery entry. Stats screen: a "Reading speed" panel with pages per hour for the last 12 weeks ("Week of 14 Dec · 32 pages/h", "no data" gaps). Screen tests for the tooltips and the empty state. The line uses `tealLight` to `teal` only, because the dark end of the brand gradient disappears on the page colour.

## 2026-12-16 08:50 · T747 Daily goal
Daily goal: `dailyGoalMinutesProvider` (default 20, 5-240 in 5 minute steps, saved under the plain settings key `stats.dailyGoalMinutes`; no schema change, no FINAL contract touched). Stats screen: a "Today" panel (time read today against the goal with the progress bar, "8 min to go" / "Goal reached", "Goal met on N of the last 30 days"). Settings: a Stats section with the goal stepper. The streak keeps its FINAL 5 minute rule. Tests: save and read back through an in-memory database, clamping, goal-day window, the panel and the stepper. Settings and Stats goldens regenerated (the phone Settings golden ends above the new section; the stepper is covered by a widget test).

## 2026-12-16 08:56 · T748 Per-book stats page
Per-book stats page (`/book/:bookId/stats`, `BookStatsScreen`, full screen above the shell with a Back button): progress and the finishing estimate (reuses `bookRemainingProvider`), tiles for time read (and days), sessions (and longest), average session, this book's pages per hour, first and last read; the same Week / Month / Year reading-time chart over this book's sessions only (`ReadingTimePanel(bookId:)`, `bookStatsDetailProvider`), and a link to the sessions sheet. Opened from the detail screen's new "Reading stats" row and by tapping a book in Time per book (`TimeBarRow.onTap`, an optional, compatible addition to the design_system component). `Records` gained `firstReadAt` / `lastReadAt` (additive). Tests: figures, toggle, never-read book, a removed book's name, desktop columns, navigation in and back from both entry points; goldens `book_stats_phone` (viewed) and the detail goldens (new row).

## 2026-12-16 09:00 · T749 Finished-books timeline
Finished timeline: domain `finishedAt(percent, lastReadAt, addedAt)` (finished at 98 %, dated by the last progress change, else the day it was added; approximate if the book is read on past 98 %) and `finishedPerMonth`; stats.md addendum. Stats screen: a "Finished" panel with a 12-month bar chart of books finished and a strip of this year's covers (newest first, tap opens the book), caption "2 in 2026" / "No finished books yet". Date rule and month counts have domain tests (year end, outside window); widget tests check the caption, the strip order, a bar tooltip and the empty state. Only books still in the library appear (documented).

## 2026-12-16 09:05 · T750 Heatmap drill-down and time-per-book range
Heatmap drill-down: `HeatmapGrid.onCellTap(DateTime)` (optional, so the component stays compatible; the tooltip still shows; component test). Tapping a day on the Stats heatmap opens a sheet of that day's sessions with the book of each row (the existing `SessionsSheet` gained a `title` and optional `bookTitles`; a row can be deleted with Undo; `daySessionsProvider`). Time per book is now its own panel (`TimePerBookPanel`): Month / Year / All time toggle and "Show all N" / "Show top 8" (domain `timePerBook(sessions, from, to)` with tests, `bookRangeProvider`, `showAllBooksProvider`, `bookNamesProvider`); a book row opens its stats page. `StatsSummary.timePerBook` is unchanged (still the all-time top 8 in the contract; the screen no longer uses it). Widget tests: range narrowing, empty period, show-all toggle, drill-down rows and titles.

## 2026-12-16 09:08 · T751 Stats layout pass and goldens
Stats layout pass: phone = one column (tiles, Today, Reading time, Records, heatmap, When you read, Reading speed, Time per book, Finished); desktop = tiles, Records and the heatmap across the page (max 1080), then two columns of panels (left: Reading time, When you read, Time per book; right: Today, Reading speed, Finished). `StatsPanel` / `StatsTileGrid` are shared widgets (`stats_panel.dart`). The Records total shows "2.6 h" with the exact time in its caption (a long "2 h 35 m" was ellipsized in a half-width phone tile); the Reading speed caption was shortened. Goldens `stats_phone`, `stats_desktop`, `stats_empty` regenerated at full height and viewed. The "owner approves the goldens" task is covered by the batch of screenshots listed in the T752 owner checklist (the owner chose to test directly at the end).

## 2026-12-16 09:48 · T752 Milestone D: more stats
Milestone D (more stats) and the whole polish pass (716-752) gate.
- `verify.sh --full` on Windows: passed (format, analyze, unit and widget tests, packages, every Windows integration test, including the new `stats_panels_test`).
- Builds: `flutter build windows --release`, `flutter build apk --debug` and `--release` (106.3 MB) all succeed, with `wakelock_plus` on both platforms.
- Emulator (`emulator-5554` only; the physical phone was never used): `delete_test`, `autoscroll_test` and `stats_panels_test` pass. `autoscroll_test` now asserts the real wakelock: held while auto-scroll runs, released after it stops (the Android keep-awake check). `delete_test` was fixed for a phone-sized screen (it tapped the confirm button while the sheet was still sliding in). Windows reruns of both pass.
- Frame budget on the emulator: `autoscroll_perf_test` in a profile build fails its 32 ms limit (EPUB worst 42 ms, 1,124 frames; PDF worst 76 ms, 816 frames) and so does the existing manual `scroll_perf_test` (EPUB worst 45 ms, PDF 42 ms, raster p50 25 ms): the emulator renders in software, so its frame times say nothing about a phone's. Windows profile numbers (worst 1-3 ms) stand. The real-phone frame check is left to the owner's check (C in OWNER_TODO); PDF auto-scroll was somewhat worse than manual PDF scrolling on the emulator, worth a look on the phone.
- Stats: `aggregateSessions` of 20,000 sessions takes 2-4 ms in the VM and 1.4 ms for 1,500 on both Windows and the emulator.
- Not flipped (the owner chose to test everything directly at the end): F-RDR-07/08/09, F-LIB-07, F-ANN-05, F-STA-04/05. They flip only after the owner's checks A-D in `harness/reviews/OWNER_TODO.md` pass. `CURRENT_PHASE` stays 8.
- Deferred: T738 (paged-mode auto-advance). Open decisions: books removed with their folder stay removed until their file is opened again (no "Add again" action); "match my pace" auto-scroll speed is not built; hover is not input for the auto-scroll idle stop.

## 2026-12-16 10:01 · Polish pass (716-752) wrapped up, ready to push
- Owner decisions after the M7d report: a removed book stays removed everywhere (no "Add again" action; only opening its file again brings it back, T727 rule); "match my pace" auto-scroll is dropped; T738 (paged-mode auto-scroll) stays deferred.
- State: tickets 716-752 are done except T738 (deferred); `verify.sh --full` passes at the last code commit; builds pass; the emulator runs pass. F-RDR-07/08/09, F-LIB-07, F-ANN-05, F-STA-04/05 stay `passes: false` until the owner's checks A-D in `harness/reviews/OWNER_TODO.md` pass. `CURRENT_PHASE` is 8 (Sync): its chat should first check that 716-752 are done or deferred.
- Push: 157+ commits ahead of `origin/main`, nothing pushed by the agent (rule); no secrets or large binaries in the outgoing diff (checked); one new dependency, `wakelock_plus` (BSD-3, vetted in T736).

## 2026-12-16 10:11 · Plan change: sync through a drive-synced folder (ADR 0013)
- Owner decision (2026-12-16): drop the Cloudflare R2 plan. Sync is a Google Drive folder kept identical by the drive client: `books/<shelf>/` shared (the app only reads it), plus `laptop/` and `phone/` device folders that only their own device writes (op logs for merging, Markdown notes, vocab, recaps). The merge model (HLC, per-device logs, tombstones) is unchanged; only the transport changed.
- Edited with the owner's approval: ADR 0013 (new), ADR 0005 (superseded), DESIGN §1, §4.2, §4.8, §7, §9, §12-§14, CONTEXT glossary, `docs/modules/sync.md`, library.md, stats.md, ADR 0012, CLAUDE.md (secrets line), `prompts.md` Phase 8 and 9, `packages/sync` description. In `features.json` the F-SYN-01..04 and F-REC-04 titles/acceptance were reworded (ids and `passes` unchanged).
- Phase 8 gets smaller (no S3 client, bucket, upload, lazy download or cloud delete) but starts with an Android spike on the Drive document provider; the tickets are written at its kickoff (801..899).

## 2026-12-16 10:19 · Plan change: sync dropped entirely (ADR 0014)
- Owner decision (2026-12-16): the laptop and the phone stay independent. No R2, no drive-synced folder, no Phase 8. ADR 0014 supersedes ADR 0005 and 0013.
- Done: DESIGN §1, 4.7, 4.8, 7, 9-14 rewritten; CONTEXT glossary; module specs (sync marked DROPPED; annotations, data, domain, stats notes); prompts.md Phase 8 marked dropped and Phase 9 made phone-only; `packages/sync` removed from the workspace; F-SYN-01..05 and F-REC-04 removed from `features.json` (owner-approved; `passes` of the rest untouched); `CURRENT_PHASE` set to 9; the Phase 8 owner items removed from OWNER_TODO.
- Left in the code on purpose (unused, harmless, avoids a schema migration): `hlc`/`deviceId` columns, `sync_state` (still holds the device id), the no-op `OpSink`, domain `mergeSessions`.
- Next: Phase 9 (Recap, phone only) once the owner's checks A-D are done.
