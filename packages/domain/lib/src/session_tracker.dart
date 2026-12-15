import 'anchor.dart';
import 'chapter_lengths.dart';
import 'session.dart';

/// The numbers of the session rules (docs/modules/stats.md, "Definitions").
final class SessionTrackerConfig {
  const SessionTrackerConfig({
    this.idle = const Duration(seconds: idleLimitSeconds),
    this.sessionBreak = const Duration(minutes: 30),
    this.minActive = const Duration(seconds: 5),
    this.maxCharsPerSecond = 60,
    this.sampleSpacing = const Duration(seconds: 1),
  });

  /// After the last input the timer runs this long, then pauses until the next input.
  final Duration idle;

  /// A silence (idle or background) of this length ends the session.
  final Duration sessionBreak;

  /// A session with less active time is dropped.
  final Duration minActive;

  /// Reading speed ceiling for counting characters read.
  final int maxCharsPerSecond;

  /// Position samples closer than this are merged.
  final Duration sampleSpacing;
}

/// The idle limit in seconds.
const idleLimitSeconds = 120;

/// The pure state machine behind one reading session. Every method takes the time; the tracker never reads a
/// clock, so tests use a fake one.
final class SessionTracker {
  SessionTracker({
    required this.sessionId,
    required this.bookId,
    required this.deviceId,
    required DateTime now,
    this.config = const SessionTrackerConfig(),
  }) : startedAt = now,
       _cursor = now,
       _lastInput = now,
       _creditEnd = now;

  final String sessionId, bookId, deviceId;
  final SessionTrackerConfig config;
  final DateTime startedAt;

  var _foreground = true;
  var _ended = false;
  DateTime _cursor; // time accounted up to
  DateTime _lastInput;
  DateTime _creditEnd; // the last moment credited
  var _activeMs = 0;
  Anchor? _lastAnchor;

  // Position samples: the active time (ms) when the top-of-screen anchor was reported. Folded into
  // [_folded] once the chapter lengths are known.
  final _samples = <({int ms, Anchor anchor})>[];
  var _folded = 0;

  /// True once a silence of `sessionBreak` was seen: the caller saves [snapshot] and starts a new tracker.
  bool get ended => _ended;

  /// The part of `[_cursor, t]` that counts, and where credit stops.
  ({int ms, DateTime end}) _credit(DateTime t) {
    if (!_foreground) return (ms: 0, end: _creditEnd);
    final limit = _lastInput.add(config.idle);
    final end = t.isBefore(limit) ? t : limit;
    if (!end.isAfter(_cursor)) return (ms: 0, end: _creditEnd);
    final ms = end.difference(_cursor).inMilliseconds;
    return (ms: ms, end: end.isAfter(_creditEnd) ? end : _creditEnd);
  }

  DateTime _clamp(DateTime t) => t.isBefore(_cursor) ? _cursor : t;

  void _advance(DateTime t) {
    final c = _credit(t);
    _activeMs += c.ms;
    _creditEnd = c.end;
    _cursor = t;
  }

  /// A resuming event ([input], [foreground]) after a silence of `sessionBreak` ends the session.
  bool _breaks(DateTime t) => t.difference(_lastInput) >= config.sessionBreak;

  void _resume(DateTime t) {
    t = _clamp(t);
    _advance(t);
    if (_breaks(t)) {
      _ended = true;
      return;
    }
    _foreground = true;
    _lastInput = t;
  }

  /// A pointer, wheel, key or page-turn event.
  void input(DateTime now) {
    if (_ended) return;
    _resume(now);
  }

  /// The anchor at the top of the screen. Counts as input only when it moved.
  void position(Anchor top, DateTime now) {
    if (_ended) return;
    if (top != _lastAnchor) input(now);
    _lastAnchor = top;
    if (_ended) return;
    final ms = _activeMs + _credit(_clamp(now)).ms;
    if (_samples.isNotEmpty &&
        ms - _samples.last.ms < config.sampleSpacing.inMilliseconds &&
        _samples.length > 1) {
      _samples[_samples.length - 1] = (ms: ms, anchor: top);
    } else {
      _samples.add((ms: ms, anchor: top));
    }
  }

  /// Forward movement of the samples in chars, each step at most `maxCharsPerSecond` per active second.
  int _chars(ChapterLengths lengths) {
    var sum = 0;
    for (var i = 1; i < _samples.length; i++) {
      final a = _samples[i - 1], b = _samples[i];
      final delta =
          lengths.charsBefore(b.anchor) - lengths.charsBefore(a.anchor);
      if (delta <= 0) continue;
      final cap = config.maxCharsPerSecond * (b.ms - a.ms) ~/ 1000;
      sum += delta < cap ? delta : cap;
    }
    return sum;
  }

  /// Folds the samples into the counter, keeping the last one as the start of the next step.
  void _fold(ChapterLengths lengths) {
    if (_samples.length < 2) return;
    _folded += _chars(lengths);
    final last = _samples.last;
    _samples
      ..clear()
      ..add(last);
  }

  void foreground(DateTime now) {
    if (_ended) return;
    _resume(now);
  }

  void background(DateTime now) {
    if (_ended) return;
    now = _clamp(now);
    _advance(now);
    _foreground = false;
  }

  /// The row as it stands at [now]; null while the active time is under `minActive`. Does not change the state.
  ReadingSession? snapshot(DateTime now, {ChapterLengths? lengths}) {
    var ms = _activeMs;
    var end = _creditEnd;
    if (!_ended) {
      final c = _credit(_clamp(now));
      ms += c.ms;
      end = c.end;
    }
    if (ms < config.minActive.inMilliseconds) return null;
    var chars = 0;
    if (lengths != null) {
      _fold(lengths);
      chars = _folded;
    }
    return ReadingSession(
      id: sessionId,
      bookId: bookId,
      deviceId: deviceId,
      startedAt: startedAt,
      endedAt: end,
      activeSeconds: ms ~/ 1000,
      charsRead: chars,
    );
  }

  /// The final row (leaving the reader).
  ReadingSession? close(DateTime now, {ChapterLengths? lengths}) =>
      snapshot(now, lengths: lengths);
}
