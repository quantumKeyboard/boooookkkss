import 'package:boooookkkss/features/annotations/annotations_sheet.dart';
import 'package:boooookkkss/features/stats/sessions_sheet.dart';
import 'package:design_system/testing.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

ReadingSession s(String id, DateTime local, int minutes, int chars) =>
    ReadingSession(
      id: id,
      bookId: 'b',
      deviceId: 'd',
      startedAt: local,
      endedAt: local.add(Duration(minutes: minutes)),
      activeSeconds: minutes * 60,
      charsRead: chars,
    );

Future<void> pump(
  WidgetTester tester,
  List<ReadingSession> sessions, {
  Size size = const Size(400, 700),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        backgroundColor: const Color(0xFF0A0B0B),
        body: Align(
          alignment: Alignment.bottomCenter,
          child: SessionsSheet(theme: chromeSheetTheme, sessions: sessions),
        ),
      ),
    ),
  );
}

void main() {
  setUpAll(loadDesignSystemFonts);

  final sessions = [
    s('c', DateTime(2026, 12, 15, 21, 40), 32, 21000), // 14 pages
    s('b', DateTime(2026, 12, 14, 8, 5), 95, 3000), // 2.0 pages
    s('a', DateTime(2026, 12, 12, 23, 59), 4, 0), // nothing measured
  ];

  test('sessionWhen and sessionPages', () {
    expect(sessionWhen(DateTime(2026, 12, 15, 21, 40)), 'Tue 15 Dec, 21:40');
    expect(sessionWhen(DateTime(2026, 1, 4, 9, 5)), 'Sun 4 Jan, 09:05');
    expect(sessionPages(0), isNull);
    expect(sessionPages(21000), '14 pages');
    expect(sessionPages(3000), '2.0 pages');
    expect(sessionPages(1500), '1.0 page');
    expect(sessionPages(450), '0.3 pages');
  });

  testWidgets('rows and the total, newest first', (tester) async {
    await pump(tester, sessions);
    expect(find.text('READING SESSIONS'), findsOneWidget);
    expect(find.text('2 h 11 min · 3 sessions'), findsOneWidget);
    expect(find.text('Tue 15 Dec, 21:40'), findsOneWidget);
    expect(find.text('32 min · 14 pages'), findsOneWidget);
    expect(find.text('1 h 35 min · 2.0 pages'), findsOneWidget);
    expect(find.text('4 min'), findsOneWidget); // no pages part
    final y = [
      for (final id in ['c', 'b', 'a'])
        tester.getTopLeft(find.byKey(Key('sessions.row.$id'))).dy,
    ];
    expect(y, [...y]..sort());
  });

  testWidgets('empty state', (tester) async {
    await pump(tester, const []);
    expect(find.byKey(const Key('sessions.empty')), findsOneWidget);
    expect(find.text('No sessions yet'), findsOneWidget);
  });

  testWidgets('golden: the sessions sheet', (tester) async {
    await pump(tester, sessions, size: const Size(400, 270));
    await expectLater(
      find.byType(SessionsSheet),
      matchesGoldenFile('goldens/sessions_sheet.png'),
    );
  });
}
