import 'package:boooookkkss/features/stats/session_recorder.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';

final t0 = DateTime.utc(2026, 12, 15, 21);

final class _Clock {
  DateTime now = t0;
  void advance(int seconds) => now = now.add(Duration(seconds: seconds));
  DateTime call() => now;
}

final class _Sink implements OpSink {
  final ops = <Map<String, Object?>>[];
  @override
  Future<void> append(
    String table,
    String rowId,
    Map<String, Object?> row,
  ) async {
    if (table == 'sessions') ops.add(row);
  }
}

Anchor at(int chapter, int offset) =>
    Anchor(bookId: 'b', chapter: chapter, offset: offset);

void main() {
  late _Clock clock;
  late _Sink sink;
  late AppDatabase db;
  late String bookId;
  var ids = 0;

  setUp(() async {
    clock = _Clock();
    sink = _Sink();
    ids = 0;
    db = AppDatabase.inMemory(opSink: sink);
    bookId = (await db.books.ensureOpened(
      partialHash: 'h',
      format: BookFormat.epub,
      localPath: '/b',
      sizeBytes: 1,
    )).id;
  });
  tearDown(() => db.close());

  SessionRecorder recorder() => SessionRecorder(
    bookId: bookId,
    repo: db.sessions,
    deviceId: 'dev',
    clock: clock.call,
    newId: () => 's${ids++}',
    checkpointEvery: Duration.zero, // no timer: the test calls checkpoint()
  );

  Future<List<ReadingSession>> rows() async =>
      (await db.sessions.watchAll().first).reversed.toList();

  test('reading 90 s then leaving saves one row with an op', () async {
    final r = recorder();
    clock.advance(60);
    r.input();
    clock.advance(30);
    await r.dispose();
    final saved = await rows();
    expect(saved.length, 1);
    expect(saved.single.activeSeconds, 90);
    expect(saved.single.deviceId, 'dev');
    expect(sink.ops.length, 1);
  });

  test('a session under 5 s is not saved', () async {
    final r = recorder();
    clock.advance(3);
    await r.dispose();
    expect(await rows(), isEmpty);
    expect(sink.ops, isEmpty);
  });

  test('idle: only 120 s are credited after the last input', () async {
    final r = recorder();
    clock.advance(10);
    r.input();
    clock.advance(300);
    await r.dispose();
    expect((await rows()).single.activeSeconds, 130);
  });

  test('checkpoints are local; an op follows after five minutes', () async {
    final r = recorder();
    clock.advance(30);
    r.input();
    r.checkpoint();
    clock.advance(30);
    r.input();
    r.checkpoint();
    await r.dispose(); // drains
    // two checkpoints (no ops) and the final save (one op)
    expect(sink.ops.length, 1);
    expect((await rows()).single.activeSeconds, 60);

    final r2 = recorder();
    for (var i = 0; i < 12; i++) {
      clock.advance(30);
      r2.input();
      r2.checkpoint();
    }
    await r2.dispose();
    // 6 minutes: one op from the 5-minute mark plus the final one
    expect(sink.ops.length, 1 + 2);
  });

  test(
    'background saves with an op; a short absence is the same session',
    () async {
      final r = recorder();
      clock.advance(20);
      r.input();
      r.lifecycle(AppLifecycleState.paused);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(sink.ops.length, 1);
      clock.advance(600);
      r.lifecycle(AppLifecycleState.resumed);
      clock.advance(10);
      r.input();
      await r.dispose();
      final saved = await rows();
      expect(saved.length, 1);
      expect(saved.single.activeSeconds, 20 + 10);
    },
  );

  test('back after 40 minutes: two sessions', () async {
    final r = recorder();
    clock.advance(20);
    r.input();
    r.lifecycle(AppLifecycleState.paused);
    clock.advance(40 * 60);
    r.lifecycle(AppLifecycleState.resumed);
    clock.advance(30);
    r.input();
    await r.dispose();
    final saved = await rows();
    expect(saved.length, 2);
    expect(saved[0].activeSeconds, 20);
    expect(saved[1].activeSeconds, 30);
    expect(saved[0].id, isNot(saved[1].id));
  });

  test('scrolling counts characters once the lengths are known', () async {
    final r = recorder()..lengths = ChapterLengths([100000]);
    for (var s = 0; s <= 60; s++) {
      r.position(Anchor(bookId: bookId, chapter: 0, offset: 20 * s));
      clock.advance(1);
    }
    await r.dispose();
    expect((await rows()).single.charsRead, 1200);
  });

  test('lengths that arrive late still count the whole session', () async {
    final r = recorder();
    for (var s = 0; s <= 60; s++) {
      r.position(Anchor(bookId: bookId, chapter: 0, offset: 20 * s));
      clock.advance(1);
      if (s == 30) r.lengths = ChapterLengths([100000]);
    }
    await r.dispose();
    expect((await rows()).single.charsRead, 1200);
  });
}
