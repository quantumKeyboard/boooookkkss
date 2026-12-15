import 'session.dart';

/// Where a speed was measured.
enum SpeedScope { book, global }

/// Characters of chapter text per active second, and how many sessions it comes from.
final class ReadingSpeed {
  const ReadingSpeed({
    required this.charsPerSecond,
    required this.sessions,
    required this.scope,
  });

  final double charsPerSecond;
  final int sessions;
  final SpeedScope scope;

  @override
  bool operator ==(Object other) =>
      other is ReadingSpeed &&
      other.charsPerSecond == charsPerSecond &&
      other.sessions == sessions &&
      other.scope == scope;

  @override
  int get hashCode => Object.hash(charsPerSecond, sessions, scope);

  @override
  String toString() => 'ReadingSpeed($charsPerSecond c/s, $sessions, $scope)';
}

const _bookSessions = 10, _globalSessions = 20;
const _minSessionSeconds = 60, _minTotalSeconds = 600;

/// The reading speed for [bookId]: the last 10 qualifying sessions of the book (active >= 60 s, chars > 0), when
/// they total at least 10 min; else the last 20 qualifying sessions of all books under the same minimum; else
/// null. Deleted sessions are ignored.
ReadingSpeed? estimateSpeed({
  required String bookId,
  required Iterable<ReadingSession> sessions,
}) {
  final good =
      sessions
          .where(
            (s) =>
                !s.deleted &&
                s.activeSeconds >= _minSessionSeconds &&
                s.charsRead > 0,
          )
          .toList()
        ..sort((a, b) {
          final c = b.startedAt.compareTo(a.startedAt);
          return c != 0 ? c : a.id.compareTo(b.id);
        });
  ReadingSpeed? of(List<ReadingSession> list, SpeedScope scope) {
    final secs = list.fold<int>(0, (n, s) => n + s.activeSeconds);
    if (list.isEmpty || secs < _minTotalSeconds) return null;
    final chars = list.fold<int>(0, (n, s) => n + s.charsRead);
    return ReadingSpeed(
      charsPerSecond: chars / secs,
      sessions: list.length,
      scope: scope,
    );
  }

  return of(
        good.where((s) => s.bookId == bookId).take(_bookSessions).toList(),
        SpeedScope.book,
      ) ??
      of(good.take(_globalSessions).toList(), SpeedScope.global);
}

/// Time to read [remainingChars] at [speed], rounded up to whole minutes. Null without a speed; zero for
/// nothing left.
Duration? remainingTime({
  required int remainingChars,
  required ReadingSpeed? speed,
}) {
  if (speed == null || speed.charsPerSecond <= 0) return null;
  if (remainingChars <= 0) return Duration.zero;
  final minutes = (remainingChars / speed.charsPerSecond / 60).ceil();
  return Duration(minutes: minutes);
}
