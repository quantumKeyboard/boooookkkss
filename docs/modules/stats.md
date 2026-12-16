# Module: stats

**Status:** FINAL (Phase 7; frozen 2026-12-15 at kickoff on the owner's instruction to run the phase through without waiting; the
owner may reopen any interface or default below at M7) · **Paths:** `packages/domain/` (all stats logic, pure Dart),
`packages/data/` (repos), `packages/design_system/` (heatmap, bars), `app/lib/features/stats/` (recorder, scanner, providers,
Stats screen), `app/lib/features/detail/` (time remaining, sessions sheet) · **Depends on:** domain, data, reader_ffi
(`chapterLength`), design_system, reader (app feature)

## Responsibility
1. **Sessions** (F-STA-01): record when and how long each book is read. A session starts when the reader is in the foreground,
   its timer pauses after 2 minutes without input, and it ends when the reader is left.
2. **Time remaining** (F-STA-02): remaining chapter text divided by the measured reading speed, layout-independent.
3. **Stats page** (F-STA-03): streak, time this week, books finished, pages per hour, yearly heatmap, time per book.

## Definitions (also in docs/CONTEXT.md)
- **Active time**: seconds the reader was in the foreground and the owner gave input (pointer, wheel, touch, key, page turn).
  After the last input the clock keeps running for at most **120 s** (the idle limit), then pauses until the next input.
  A gap longer than 120 s is credited as exactly 120 s. Time in the background is never credited past those 120 s.
- **Session**: one row. Wall interval `startedAt..endedAt`, `activeSeconds` (<= the interval), `charsRead`. The reader opening
  counts as input. A session survives pauses, but a gap of **30 min** (idle or background) ends it; the next input starts a new one.
  Leaving the reader (close, back, app paused for good) ends it. A session with less than **5 s** of active time is dropped.
  A session belongs to the **local calendar day of its `startedAt`** (viewer's time zone); one that crosses midnight is not split.
- **chars read** (`charsRead`): characters of **chapter text** (layout-independent, docs/CONTEXT.md) the top-of-screen anchor
  moved forward during the session, **clamped to 60 chars per active second** since the previous sample, so jumps (TOC, search,
  go-to, the slider) and skimming add almost nothing. Moving backwards adds nothing (re-reading is time, not progress).
- **Standard page**: **1,500 chars** of chapter text (about 250 words). Pages per hour = (chars read / 1,500) / active hours,
  over the last 30 days. Real page counts are never used: they depend on font size and window.
- **Reading speed**: chars per active second from the **last 10 qualifying sessions of the book** (qualifying: active >= 60 s and
  charsRead > 0), as sum(chars) / sum(seconds), when those sessions total >= 10 min of active time. Otherwise the same over
  the **last 20 qualifying sessions of all books**, with the same 10-minute minimum. Otherwise none (no estimate is shown).
- **Time remaining** = (book total chars − chars before the saved position) / speed. Shown "X h Y min remaining · based on N reading
  sessions" (N = sessions used; under 1 h "Y min remaining"; under 1 min "Less than a minute remaining"). With a global
  speed the same text is used (N counts the sessions that gave the speed).
- **Streak**: consecutive local days with **>= 5 min** of active time. Today counts when it has reached 5 min; if it has not yet,
  the streak is counted back from yesterday, so it does not read 0 in the morning. Also the longest streak.
- **Books finished**: books whose saved progress is **>= 98 %** (not deleted), all time.
- **Heatmap**: the last 53 weeks ending this week, weeks start Monday. Level 0 = none; 1 = under 15 min; 2 = under 30; 3 = under 60;
  4 = 60 min or more (active time that day, all devices).
- **Time per book**: all-time active time, the 8 books with most time, longest first.
- **Time this week**: active time since Monday 00:00 local.

## Sync-readiness (Phase 8)
(The transport is the drive-synced folder, ADR 0013; the merge rules below are unchanged.)
- Only `sessions` is synced; everything shown is **derived** from the union of all devices' sessions. Each session id is written
  by one device (UUIDv7, its `deviceId`) and its fields only grow while it is open, so the merge rule is:
  **union by id; for the same id keep the row with the larger `(activeSeconds, endedAt)`; a tombstone (`deleted = 1`) wins.**
  `mergeSessions` implements and property-tests it (commutative, associative, idempotent).
- `SessionsRepo.save` checkpoints locally every 30 s while open (no op) and appends an op on background, end and every 5 min of a
  long session. Repeated ops of one id are harmless (the rule above). A hard crash can lose at most the last 5 min from other devices.
- Not synced: chapter lengths (derived from the book, device-local), speed, caches.

## domain additions (Phase 7, pure Dart)
```dart
final class ReadingSession {                       // immutable
  final String id, bookId, deviceId;
  final DateTime startedAt, endedAt;
  final int activeSeconds, charsRead;
  final bool deleted;
  ReadingSession copyWith({...});
}
/// Union by id; the larger (activeSeconds, endedAt) wins, a tombstone wins. Pure, property-tested.
List<ReadingSession> mergeSessions(Iterable<ReadingSession> a, Iterable<ReadingSession> b);

/// Characters of chapter text per chapter, layout-independent. Fixed layout: one entry per page.
final class ChapterLengths {
  ChapterLengths(List<int> lengths);               // unmodifiable
  int get chapterCount;  int get total;
  int charsBefore(Anchor a);                       // sum of earlier chapters + min(offset, length); clamped; out-of-range chapter -> total
  Uint8List encode();  static ChapterLengths decode(Uint8List bytes);   // versioned, varint
}

/// The pure state machine behind a session. All times are passed in: tests use a fake clock.
final class SessionTrackerConfig {
  const SessionTrackerConfig({idle = const Duration(seconds: 120), sessionBreak = const Duration(minutes: 30),
                              minActive = const Duration(seconds: 5), maxCharsPerSecond = 60, sampleSpacing = const Duration(seconds: 1)});
}
final class SessionTracker {
  SessionTracker({required String sessionId, required String bookId, required String deviceId,
                  required DateTime now, SessionTrackerConfig config});     // starts in the foreground; creation = input
  void input(DateTime now);                        // pointer / key / page turn; may end the session (gap >= sessionBreak)
  void position(Anchor top, DateTime now);         // a top-of-screen report; also counts as input only when it changed
  void foreground(DateTime now);   void background(DateTime now);
  /// The row as it stands at [now] (credits idle up to the limit). [lengths] null -> charsRead stays 0 until it is known.
  /// Returns null while active time < minActive.
  ReadingSession? snapshot(DateTime now, {ChapterLengths? lengths});
  /// True once a gap >= sessionBreak was seen: the caller saves [snapshot] and starts a new tracker.
  bool get ended;
  ReadingSession? close(DateTime now, {ChapterLengths? lengths});   // final snapshot
}

enum SpeedScope { book, global }
final class ReadingSpeed { final double charsPerSecond; final int sessions; final SpeedScope scope; }
/// Per the definitions above; null = no estimate.
ReadingSpeed? estimateSpeed({required String bookId, required Iterable<ReadingSession> sessions});
Duration? remainingTime({required int remainingChars, required ReadingSpeed? speed});   // null without speed; 0 chars -> Duration.zero

const standardPageChars = 1500, streakMinSeconds = 300, idleLimitSeconds = 120;
final class DayKey { /* local calendar date value type: year, month, day; Comparable; DayKey.of(DateTime local) */ }
final class StatsSummary {
  final int currentStreak, longestStreak;  final Duration timeThisWeek;  final int booksFinished;  final double? pagesPerHour;
  final List<HeatmapDay> heatmap;  final List<BookTime> timePerBook;     // see below
}
final class HeatmapDay { final DayKey day; final int activeSeconds; final int level; }   // level 0..4
final class BookTime { final String bookId; final int activeSeconds; }
StatsSummary computeStats({required Iterable<ReadingSession> sessions, required Iterable<double> finishedPercents,
                           required DateTime now});   // now is local; deleted sessions are ignored
```
`snapshot` credits `min(now − lastInput, idle)` when the timer is running, so a session read for a minute and then left has
60 s, not 0. `charsRead` is computed from the stored `(activeAt, anchor)` samples (one per `sampleSpacing`, the latest kept in
a window) with the clamp, so it can be recomputed whenever `lengths` arrives; samples are folded into a counter once `lengths`
is known.

## data additions (Phase 7): schema version 4
- New **device-local** table `book_chapter_lengths(bookId TEXT PK references books, chapterCount INT, lengths BLOB, complete BOOL)`
  (`ChapterLengths.encode()`; a scan may be saved partial and resumed).
- The `sessions` table is unchanged (DESIGN §11); `SessionRow` <-> `ReadingSession`.
```dart
// AppDatabase gains:  SessionsRepo get sessions;  ChapterLengthsRepo get chapterLengths;
abstract interface class SessionsRepo {
  /// Upsert by id with merge semantics (never replaces a row by a smaller one). [emitOp] false = local checkpoint.
  Future<void> save(ReadingSession s, {bool emitOp = true});
  Stream<List<ReadingSession>> watchAll();          // live (not deleted), newest startedAt first
  Stream<List<ReadingSession>> watchBook(String bookId);
}
abstract interface class ChapterLengthsRepo {
  Future<({ChapterLengths lengths, bool complete})?> get(String bookId);
  Stream<ChapterLengths?> watchComplete(String bookId);   // emits only complete tables
  Future<void> save(String bookId, ChapterLengths lengths, {required bool complete});   // complete -> also sets books.charCount (no op: derived)
}
```
Every `SessionsRepo.save` with `emitOp` goes through `OpSink`. `deviceId` comes from `AppDatabase.deviceId()`.

## app (features/stats, features/detail, reader)
- **ChapterLengthsScanner**: when the reader opens a book without a complete table, a background task opens **its own** `BookDocument`
  (so the reader's 4-chapter text cache is not evicted), calls `chapterLength` per chapter with a short yield between chapters,
  saves partial results every 25 chapters and the full table at the end; cancelled when the reader closes, resumed on the next open.
  Books without a text layer get an all-zero table (complete). No FFI on the UI isolate (the call is already in the helper isolate).
- **SessionRecorder** (Riverpod, one per open reader): owns a `SessionTracker` with the real clock (`clockProvider`, overridable),
  feeds it from a `Listener` over the whole reader (pointer down/move/signal), the reader's key handler, `reportPosition`
  and `AppLifecycleListener` (resumed = foreground, other states = background), checkpoints every 30 s, saves with an op on
  background / end / every 5 min, saves on dispose (leaving the reader). On `ended` it saves and starts a new tracker.
- **Providers**: `sessionsProvider` (all), `bookSessionsProvider(bookId)`, `chapterLengthsProvider(bookId)`,
  `readingSpeedProvider(bookId)`, `bookRemainingProvider(bookId)` (-> `({Duration time, int sessions})?`), `statsSummaryProvider`.
- **Book detail**: the progress caption becomes "X h Y min remaining · based on N reading sessions" when a remaining time exists, otherwise
  keeps "NN % read · Reading time appears after your first sessions". A **Reading sessions ›** link row opens a sheet listing the book's
  sessions (date, time of day, active time, pages read), newest first.
- **Stats screen** (VISUAL_SPEC §5.8, replaces the placeholder): tiles Streak (caption "Longest N"), Time this week, Books finished,
  Pages per hour (em dash without data); the yearly heatmap tile (month labels, 5 levels, tooltip/semantics "Mar 4: 52 min");
  the time-per-book tile (8 bars). Empty state: tiles show 0 / em dash, the heatmap all level 0, bars "Nothing read yet".
  Home's streak and "time left" (VISUAL_SPEC §5.4) are not Phase 7: Home stays as built; the providers are ready for it.
- design_system gains `HeatmapGrid` and `TimeBars` (golden-tested); no raw colours in `app/`.

## Rules
- No FFI or file IO on the UI isolate. Time always comes from `clockProvider` in app code; the tracker never reads the clock.
- No page numbers anywhere in stored stats. Sessions are append-only in spirit: no UI edits them in Phase 7 (added after M7, owner-approved: the only change is that the owner can *delete* a session, one or all of a book's, with a 5 s undo window; it is written as `deleted: true`, which wins every merge, so a delete cannot be undone after the window).
- Numbers always `statNumber` (Oswald). Teal heatmap levels per VISUAL_SPEC §5.8.

## Tests
Fake-clock tests of every tracker transition (start, idle pause at 120 s, credit cap, resume, background, 30-min break, 5 s minimum,
midnight); property tests of `mergeSessions` and `ChapterLengths` round trip; speed / remaining / streak / heatmap table tests with
fixed dates (including DST days); repo tests in memory and the `schema_v4` migration test; recorder widget test with a fake clock
and fake document; scanner test against the real fixtures (lengths equal across two layouts, partial resume); goldens for the Stats
screen (phone, desktop, empty) and the new components; integration tests on Windows and the emulator.

## Extra stats (addendum, after M7, owner-approved)
Additive: `StatsSummary` and `computeStats` are unchanged. `packages/domain/lib/src/stats_detail.dart` adds
`aggregateSessions({sessions, now}) -> StatsDetail`, one O(n) pass over the non-deleted sessions of every device:
- **Days and months**: `secondsOn(DayKey)`, `lastDays(n)`, `lastMonths(n)`; a session counts on the local day of its `startedAt`
  (same rule as the heatmap, so a session that crosses midnight stays on its start day).
- **Hour of day**: `hourSeconds` (24 values). A session's `activeSeconds` are split in proportion to the wall time of
  `startedAt..endedAt` spent in each local hour; a span of a day or more, or an end before the start, counts wholly in the start hour.
- **Weekdays**: `weekdaySeconds` (0 = Monday) and `weekdayAverageSeconds(i)` = total / number of that weekday between the first reading
  day and today.
- **Pace trend**: `paceTrend(weeks)`, pages per hour per Monday-to-Sunday week (`charsRead / 1500` over active hours); null where no
  session of the week moved the position.
- **Records**: total time, chars, words (`chars / 6`, shown as "about"), pages (`chars / 1500`), sessions, average and longest session,
  best day (earliest on ties), active days, words per minute, `daysMeeting(seconds)` (goal days).
- Performance: the time-zone offset is looked up at both ends of each week and reused where they agree (a lookup costs about 7 us on
  Windows); 20,000 sessions aggregate in about 3 ms in the VM. Over 16 ms on the phone would mean moving it to `Isolate.run`.
- The finished-books count, streaks and heatmap stay with `computeStats`.
- **Finished-books timeline** (T749): `finishedAt(percent, lastReadAt, addedAt)` gives a finished book (progress at or past 98 %) the date of
  its last progress change, else the day it was added; `finishedPerMonth(dates, now, months)` counts them per calendar month. The date is
  approximate: reading on past 98 % moves it later. Only books still in the library are listed (the Books finished tile counts removed ones too).
