import 'package:boooookkkss/features/common/confirm_sheet.dart';
import 'package:boooookkkss/features/common/pending_deletes.dart';
import 'package:boooookkkss/features/common/undo_snackbar.dart';
import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Host extends ConsumerWidget {
  const _Host({required this.writes, required this.alive, this.confirm});

  final List<String> writes;
  final Set<String> alive;
  final void Function(ConfirmResult?)? confirm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hidden = ref.watch(pendingDeletesProvider);
    return Scaffold(
      backgroundColor: BkColors.ink,
      body: Column(
        children: [
          if (alive.contains('row') && !hidden.contains('row'))
            const Text('Highlight: "it is a truth"', key: Key('row')),
          TextButton(
            key: const Key('delete'),
            onPressed: () => deleteWithUndo(
              context,
              ref,
              id: 'row',
              message: 'Highlight deleted',
              commit: () async {
                writes.add('row');
                alive.remove('row');
              },
            ),
            child: const Text('Delete'),
          ),
          TextButton(
            key: const Key('ask'),
            onPressed: () async {
              final result = await showConfirmSheet(
                context,
                title: 'Remove "Pride and Prejudice" from your library?',
                body: 'Your file stays where it is. Your highlights, notes, vocabulary and reading history are kept.',
                confirmLabel: 'Remove',
                optionLabel:
                    'Also delete its highlights, notes and reading history',
              );
              confirm?.call(result);
            },
            child: const Text('Ask'),
          ),
        ],
      ),
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  List<String> writes, {
  Set<String>? alive,
  Size size = const Size(400, 800),
  void Function(ConfirmResult?)? confirm,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  alive ??= {'row'};
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: BkTheme.dark(),
        home: _Host(writes: writes, alive: alive, confirm: confirm),
      ),
    ),
  );
}

void main() {
  setUpAll(loadDesignSystemFonts);

  testWidgets('delete hides the row, shows Undo and writes after the window', (
    tester,
  ) async {
    final writes = <String>[];
    await _pump(tester, writes);
    await tester.tap(find.byKey(const Key('delete')));
    await tester.pump();
    expect(find.byKey(const Key('row')), findsNothing);
    expect(find.text('Highlight deleted'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    expect(writes, isEmpty);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(writes, ['row']);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('row')), findsNothing);
  });

  testWidgets('Undo brings the row back and writes nothing', (tester) async {
    final writes = <String>[];
    await _pump(tester, writes);
    await tester.tap(find.byKey(const Key('delete')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(find.byKey(const Key('row')), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    expect(writes, isEmpty);
  });

  testWidgets('the confirm sheet on a phone returns the checkbox', (
    tester,
  ) async {
    ConfirmResult? got;
    var answered = false;
    await _pump(
      tester,
      [],
      confirm: (r) {
        got = r;
        answered = true;
      },
    );
    await tester.tap(find.byKey(const Key('ask')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('confirm.title')), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm.option')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('confirm.ok')));
    await tester.pumpAndSettle();
    expect(answered, isTrue);
    expect(got?.option, isTrue);
  });

  testWidgets('cancelling returns null', (tester) async {
    ConfirmResult? got = (option: true);
    await _pump(tester, [], confirm: (r) => got = r);
    await tester.tap(find.byKey(const Key('ask')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm.cancel')));
    await tester.pumpAndSettle();
    expect(got, isNull);
  });

  testWidgets('on a wide window the confirm is a centred card', (tester) async {
    await _pump(tester, [], size: const Size(1200, 800));
    await tester.tap(find.byKey(const Key('ask')));
    await tester.pumpAndSettle();
    final card = tester.getRect(find.byKey(const Key('confirm.title')));
    expect(card.center.dx, greaterThan(400));
    expect(card.width, lessThanOrEqualTo(420));
  });

  testWidgets('golden: confirm sheet on a phone', (tester) async {
    await _pump(tester, []);
    await tester.tap(find.byKey(const Key('ask')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/confirm_phone.png'),
    );
  });

  testWidgets('golden: confirm card on desktop', (tester) async {
    await _pump(tester, [], size: const Size(1000, 600));
    await tester.tap(find.byKey(const Key('ask')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/confirm_desktop.png'),
    );
  });

  testWidgets('golden: undo snackbar', (tester) async {
    await _pump(tester, [], size: const Size(400, 300));
    await tester.tap(find.byKey(const Key('delete')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/undo_snackbar.png'),
    );
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
  });
}
