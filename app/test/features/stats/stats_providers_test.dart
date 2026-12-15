import 'package:boooookkkss/features/stats/chapter_lengths_scanner.dart';
import 'package:boooookkkss/features/stats/stats_format.dart';
import 'package:boooookkkss/features/stats/stats_providers.dart';
import 'package:boooookkkss/features/reader/reader_providers.dart';
import 'package:domain/domain.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

var n = 0;
ReadingSession s(
  String book, {
  int active = 120,
  int chars = 2400,
  int day = 1,
}) => ReadingSession(
  id: 's${n++}',
  bookId: book,
  deviceId: 'd',
  startedAt: DateTime.utc(2026, 12, day),
  endedAt: DateTime.utc(2026, 12, day, 1),
  activeSeconds: active,
  charsRead: chars,
);

ProviderContainer container({
  List<ReadingSession> sessions = const [],
  ChapterLengths? lengths,
  Anchor? at,
}) {
  final c = ProviderContainer(
    overrides: [
      sessionsProvider.overrideWith((ref) => Stream.value(sessions)),
      chapterLengthsProvider.overrideWith((ref, id) => Stream.value(lengths)),
      bookProgressProvider.overrideWith(
        (ref, id) => Stream.value(
          at == null
              ? null
              : BookProgress(
                  anchor: at,
                  percent: 0.4,
                  updatedAt: DateTime.utc(2026),
                ),
        ),
      ),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

Future<void> settle(ProviderContainer c) async {
  c.listen(sessionsProvider, (_, _) {});
  c.listen(chapterLengthsProvider('b'), (_, _) {});
  c.listen(bookProgressProvider('b'), (_, _) {});
  await Future<void>.delayed(const Duration(milliseconds: 10));
}

void main() {
  final enough = [
    for (var i = 0; i < 5; i++) s('b', day: i + 1),
  ]; // 20 chars/s, 5 sessions
  final lengths = ChapterLengths([50000, 50000]);

  test('remaining = chars left / speed, and N sessions', () async {
    final c = container(
      sessions: enough,
      lengths: lengths,
      at: const Anchor(bookId: 'b', chapter: 0, offset: 40000),
    );
    await settle(c);
    final r = c.read(bookRemainingProvider('b'))!;
    expect(r.time, const Duration(minutes: 50)); // 60,000 / 20 = 3,000 s
    expect(r.sessions, 5);
  });

  test('not started: the whole book', () async {
    final c = container(sessions: enough, lengths: lengths);
    await settle(c);
    expect(
      c.read(bookRemainingProvider('b'))!.time,
      const Duration(minutes: 84),
    );
  });

  test('null without sessions, without lengths, or without text', () async {
    for (final c in [
      container(lengths: lengths),
      container(sessions: enough),
      container(sessions: enough, lengths: ChapterLengths([0, 0])),
    ]) {
      await settle(c);
      expect(c.read(bookRemainingProvider('b')), isNull);
    }
  });

  test('another book uses the global speed', () async {
    final c = container(sessions: enough, lengths: lengths);
    await settle(c);
    expect(c.read(readingSpeedProvider('other'))!.scope, SpeedScope.global);
    expect(c.read(readingSpeedProvider('b'))!.scope, SpeedScope.book);
  });

  test('at the very end: nothing left', () async {
    final c = container(
      sessions: enough,
      lengths: lengths,
      at: const Anchor(bookId: 'b', chapter: 1, offset: 50000),
    );
    await settle(c);
    expect(c.read(bookRemainingProvider('b'))!.time, Duration.zero);
  });

  group('formatting', () {
    test('formatDuration', () {
      expect(formatDuration(const Duration(minutes: 5)), '5 min');
      expect(formatDuration(const Duration(minutes: 59, seconds: 40)), '1 h');
      expect(
        formatDuration(const Duration(hours: 3, minutes: 20)),
        '3 h 20 min',
      );
      expect(formatDuration(const Duration(hours: 2)), '2 h');
    });
    test('remainingCaption', () {
      expect(
        remainingCaption(const Duration(hours: 3, minutes: 20), 4),
        '3 h 20 min remaining · based on 4 reading sessions',
      );
      expect(
        remainingCaption(const Duration(minutes: 1), 1),
        '1 min remaining · based on 1 reading session',
      );
      expect(
        remainingCaption(Duration.zero, 2),
        'Less than a minute remaining · based on 2 reading sessions',
      );
    });
    test('formatTotal', () {
      expect(formatTotal(Duration.zero), '0 m');
      expect(formatTotal(const Duration(hours: 3, minutes: 20)), '3 h 20 m');
    });
  });
}
