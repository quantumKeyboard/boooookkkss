import 'package:boooookkkss/features/common/pending_deletes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ProviderContainer make() {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    return c;
  }

  testWidgets('an id is hidden at once and written once after the window', (
    tester,
  ) async {
    final c = make();
    final writes = <String>[];
    c.listen(pendingDeletesProvider, (_, _) {});
    final pending = c.read(pendingDeletesProvider.notifier);
    pending.schedule('a', () async => writes.add('a'));
    expect(c.read(pendingDeletesProvider), {'a'});
    expect(writes, isEmpty);
    await tester.pump(const Duration(seconds: 4));
    expect(writes, isEmpty);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(writes, ['a']);
    expect(c.read(pendingDeletesProvider), isEmpty);
    await tester.pump(const Duration(seconds: 30));
    expect(writes, ['a'], reason: 'once');
  });

  testWidgets('Undo brings it back and writes nothing', (tester) async {
    final c = make();
    final writes = <String>[];
    c.listen(pendingDeletesProvider, (_, _) {});
    final pending = c.read(pendingDeletesProvider.notifier);
    pending.schedule('a', () async => writes.add('a'));
    pending.undo('a');
    expect(c.read(pendingDeletesProvider), isEmpty);
    await tester.pump(const Duration(seconds: 30));
    expect(writes, isEmpty);
  });

  testWidgets('two deletes have independent windows', (tester) async {
    final c = make();
    final writes = <String>[];
    c.listen(pendingDeletesProvider, (_, _) {});
    final pending = c.read(pendingDeletesProvider.notifier);
    pending.schedule('a', () async => writes.add('a'));
    await tester.pump(const Duration(seconds: 3));
    pending.schedule('b', () async => writes.add('b'));
    await tester.pump(const Duration(seconds: 3)); // a's window ended
    await tester.pump();
    expect(writes, ['a']);
    expect(c.read(pendingDeletesProvider), {'b'});
    pending.undo('b');
    await tester.pump(const Duration(seconds: 30));
    expect(writes, ['a']);
  });

  testWidgets('commitAll writes everything now', (tester) async {
    final c = make();
    final writes = <String>[];
    c.listen(pendingDeletesProvider, (_, _) {});
    final pending = c.read(pendingDeletesProvider.notifier);
    pending.schedule('a', () async => writes.add('a'));
    pending.schedule('b', () async => writes.add('b'));
    pending.commitAll();
    await tester.pump();
    expect(writes, ['a', 'b']);
    expect(c.read(pendingDeletesProvider), isEmpty);
  });

  testWidgets(
    'disposing the container (leaving the screen) writes what is pending',
    (tester) async {
      final c = ProviderContainer();
      final writes = <String>[];
      c.listen(pendingDeletesProvider, (_, _) {});
      c
          .read(pendingDeletesProvider.notifier)
          .schedule('a', () async => writes.add('a'));
      c.dispose();
      await tester.pump();
      expect(writes, ['a']);
    },
  );

  testWidgets('scheduling the same id twice writes once', (tester) async {
    final c = make();
    final writes = <String>[];
    c.listen(pendingDeletesProvider, (_, _) {});
    final pending = c.read(pendingDeletesProvider.notifier);
    pending.schedule('a', () async => writes.add('1'));
    pending.schedule('a', () async => writes.add('2'));
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(writes, ['1']);
  });

  testWidgets('a failing write still un-hides the id', (tester) async {
    final c = make();
    c.listen(pendingDeletesProvider, (_, _) {});
    final pending = c.read(pendingDeletesProvider.notifier);
    pending.schedule('a', () async => throw StateError('disk'));
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(c.read(pendingDeletesProvider), isEmpty);
    expect(tester.takeException(), isA<StateError>());
  });
}
