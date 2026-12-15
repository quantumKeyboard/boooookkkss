import 'dart:math';

import 'package:domain/domain.dart';
import 'package:test/test.dart';

ReadingSession s(
  String id, {
  int active = 60,
  int endMs = 1000,
  bool deleted = false,
  String book = 'b1',
}) => ReadingSession(
  id: id,
  bookId: book,
  deviceId: 'd1',
  startedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
  endedAt: DateTime.fromMillisecondsSinceEpoch(endMs, isUtc: true),
  activeSeconds: active,
  charsRead: active * 10,
  deleted: deleted,
);

void main() {
  test('value equality and copyWith', () {
    expect(s('a'), s('a'));
    expect(s('a').hashCode, s('a').hashCode);
    expect(s('a'), isNot(s('a', active: 61)));
    expect(s('a').copyWith(activeSeconds: 5).activeSeconds, 5);
    expect(s('a').copyWith(deleted: true).deleted, isTrue);
  });

  group('mergeSessions', () {
    test('union by id', () {
      final m = mergeSessions([s('a')], [s('b')]);
      expect(m.map((x) => x.id).toSet(), {'a', 'b'});
    });

    test('the larger (activeSeconds, endedAt) wins for one id', () {
      final small = s('a', active: 10, endMs: 5);
      final big = s('a', active: 30, endMs: 3);
      expect(mergeSessions([small], [big]).single, big);
      expect(mergeSessions([big], [small]).single, big);
      final later = s('a', active: 30, endMs: 9);
      expect(mergeSessions([big], [later]).single, later);
    });

    test('a tombstone wins and is never undone', () {
      final live = s('a', active: 99, endMs: 99);
      final dead = s('a', active: 1, deleted: true);
      expect(mergeSessions([live], [dead]).single.deleted, isTrue);
      expect(mergeSessions([dead], [live]).single.deleted, isTrue);
    });

    test('sorted newest first, then by id', () {
      ReadingSession at(String id, int start) => s(id).copyWith(
        startedAt: DateTime.fromMillisecondsSinceEpoch(start, isUtc: true),
      );
      final m = mergeSessions([at('b', 5), at('a', 5)], [at('c', 9)]);
      expect(m.map((x) => x.id), ['c', 'a', 'b']);
    });

    test('commutative, associative and idempotent on random input', () {
      final rnd = Random(7);
      List<ReadingSession> gen() => [
        for (var i = 0; i < rnd.nextInt(12); i++)
          s(
            'id${rnd.nextInt(6)}',
            active: rnd.nextInt(5) * 10,
            endMs: rnd.nextInt(4) * 100,
            deleted: rnd.nextInt(6) == 0,
          ),
      ];
      // Within one list an id may repeat: merging with an empty list normalises it.
      List<ReadingSession> n(List<ReadingSession> x) => mergeSessions(x, []);
      for (var i = 0; i < 200; i++) {
        final a = gen(), b = gen(), c = gen();
        expect(mergeSessions(a, b), mergeSessions(b, a));
        expect(
          mergeSessions(mergeSessions(a, b), c),
          mergeSessions(a, mergeSessions(b, c)),
        );
        expect(mergeSessions(n(a), n(a)), n(a));
      }
    });
  });
}
