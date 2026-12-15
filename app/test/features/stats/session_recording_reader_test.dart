import 'package:boooookkkss/features/reader/scroll_reader_view.dart';
import 'package:boooookkkss/features/stats/session_recorder.dart';
import 'package:flutter_test/flutter_test.dart';

import '../reader/fakes.dart';
import '../reader/reader_harness.dart';

final t0 = DateTime.utc(2026, 12, 15, 21);

void main() {
  testWidgets('the reader records a session: scroll, wait, leave', (
    tester,
  ) async {
    final doc = FakeBookDocument(contentTop: 10, contentBottom: 510);
    var now = t0;
    final h = ReaderHarness(doc);
    await h.pump(
      tester,
      recordSessions: true,
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    now = now.add(const Duration(seconds: 45));
    await tester.drag(find.byType(ScrollReaderView), const Offset(0, -600));
    await h.settle(tester, rounds: 4);
    now = now.add(const Duration(seconds: 20));
    await h.close(tester);
    final saved = await h.resolve(tester, h.db.sessions.watchAll().first);
    expect(saved.length, 1);
    expect(saved.single.activeSeconds, 65);
    expect(saved.single.bookId, h.bookId);
  });
}
