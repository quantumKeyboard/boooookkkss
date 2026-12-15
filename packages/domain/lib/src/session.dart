/// One reading session: a continuous reading period of one book on one device (docs/modules/stats.md).
///
/// Rows only grow while a session is open and are written by one device, so merging two copies is
/// [mergeSessions].
final class ReadingSession {
  const ReadingSession({
    required this.id,
    required this.bookId,
    required this.deviceId,
    required this.startedAt,
    required this.endedAt,
    required this.activeSeconds,
    required this.charsRead,
    this.deleted = false,
  });

  final String id, bookId, deviceId;
  final DateTime startedAt, endedAt;

  /// Seconds the timer ran (foreground, input within the idle limit).
  final int activeSeconds;

  /// Chapter-text characters the position moved forward (clamped; see the spec).
  final int charsRead;

  /// Tombstone: wins every merge.
  final bool deleted;

  ReadingSession copyWith({
    DateTime? startedAt,
    DateTime? endedAt,
    int? activeSeconds,
    int? charsRead,
    bool? deleted,
  }) => ReadingSession(
    id: id,
    bookId: bookId,
    deviceId: deviceId,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt ?? this.endedAt,
    activeSeconds: activeSeconds ?? this.activeSeconds,
    charsRead: charsRead ?? this.charsRead,
    deleted: deleted ?? this.deleted,
  );

  @override
  bool operator ==(Object other) =>
      other is ReadingSession &&
      other.id == id &&
      other.bookId == bookId &&
      other.deviceId == deviceId &&
      other.startedAt == startedAt &&
      other.endedAt == endedAt &&
      other.activeSeconds == activeSeconds &&
      other.charsRead == charsRead &&
      other.deleted == deleted;

  @override
  int get hashCode => Object.hash(
    id,
    bookId,
    deviceId,
    startedAt,
    endedAt,
    activeSeconds,
    charsRead,
    deleted,
  );

  @override
  String toString() =>
      'ReadingSession($id, $bookId, ${activeSeconds}s, $charsRead chars)';
}

/// The larger of two copies of one session: more active seconds, then the later end; a tombstone beats both.
ReadingSession _pick(ReadingSession a, ReadingSession b) {
  if (a.deleted != b.deleted) return a.deleted ? a : b;
  final c = a.activeSeconds.compareTo(b.activeSeconds);
  if (c != 0) return c > 0 ? a : b;
  final e = a.endedAt.compareTo(b.endedAt);
  if (e != 0) return e > 0 ? a : b;
  // Fully tied on the ordering keys: break the tie on the rest so the result does not depend on argument order.
  final k = a.charsRead.compareTo(b.charsRead);
  if (k != 0) return k > 0 ? a : b;
  return a.deviceId.compareTo(b.deviceId) >= 0 ? a : b;
}

/// Union by id of two session lists; for one id the larger copy wins and a tombstone wins. Commutative,
/// associative and idempotent. The result is newest `startedAt` first, then by id.
List<ReadingSession> mergeSessions(
  Iterable<ReadingSession> a,
  Iterable<ReadingSession> b,
) {
  final byId = <String, ReadingSession>{};
  for (final s in [...a, ...b]) {
    final old = byId[s.id];
    byId[s.id] = old == null ? s : _pick(old, s);
  }
  return byId.values.toList()..sort((x, y) {
    final c = y.startedAt.compareTo(x.startedAt);
    return c != 0 ? c : x.id.compareTo(y.id);
  });
}
