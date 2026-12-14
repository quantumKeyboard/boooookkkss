import 'package:boooookkkss/features/library/android_folder_source.dart';
import 'package:boooookkkss/features/library/library_providers.dart';
import 'package:boooookkkss/features/library/resume_rescan.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('boooookkkss/saf');
  late AppDatabase db;
  late List<MethodCall> calls;
  Object? Function(MethodCall) handler = (_) => null;

  setUp(() {
    db = AppDatabase.inMemory();
    calls = [];
    handler = (_) => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return handler(call);
        });
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await db.close();
  });

  AndroidFolderSource source() =>
      AndroidFolderSource(library: db.library, supportDir: '/data/app');

  test('pick records a SAF root whose path is a mirror directory', () async {
    handler = (c) => {'uri': 'content://tree/books', 'name': 'Books'};
    final root = (await source().pick())!;
    expect(root.kind, RootKind.saf);
    expect(root.uri, 'content://tree/books');
    expect(root.displayName, 'Books');
    expect(root.path, startsWith('/data/app/saf/'));
    expect(calls.single.method, 'pickTree');
    // The same tree again is the same root.
    expect((await source().pick())!.id, root.id);
    expect(await db.library.roots(), hasLength(1));
  });

  test('cancelling the picker adds nothing', () async {
    expect(await source().pick(), isNull);
    expect(await db.library.roots(), isEmpty);
  });

  test(
    'sync mirrors the tree into the root path while the grant lasts',
    () async {
      handler = (c) => switch (c.method) {
        'pickTree' => {'uri': 'content://tree/x', 'name': 'X'},
        'hasGrant' => true,
        _ => <String, Object?>{'copied': 1, 'skipped': 0, 'removed': 0},
      };
      final root = (await source().pick())!;
      await source().sync(root);
      final sync = calls.last;
      expect(sync.method, 'sync');
      expect(sync.arguments, {'uri': 'content://tree/x', 'dest': root.path});
    },
  );

  test('sync does nothing once the grant was revoked', () async {
    handler = (c) => switch (c.method) {
      'pickTree' => {'uri': 'content://tree/x', 'name': 'X'},
      'hasGrant' => false,
      _ => null,
    };
    final root = (await source().pick())!;
    await source().sync(root);
    expect(calls.map((c) => c.method), ['pickTree', 'hasGrant']);
  });

  test('release drops the grant, the mirror and the root', () async {
    handler = (c) => c.method == 'pickTree'
        ? {'uri': 'content://tree/x', 'name': 'X'}
        : null;
    final root = (await source().pick())!;
    await source().release(root);
    expect(calls.last.method, 'release');
    expect(await db.library.roots(), isEmpty);
  });

  test('a plain folder is not synced', () async {
    final folder = await db.library.addRoot(
      kind: RootKind.folder,
      path: '/x',
      displayName: 'x',
    );
    await source().sync(folder);
    expect(calls, isEmpty);
  });

  testWidgets('resuming rescans, at most once per gap', (tester) async {
    var rescans = 0;
    final overrides = [
      libraryActionsProvider.overrideWith(
        (ref) => _CountingActions(ref, () => rescans++),
      ),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: const ResumeRescan(
          enabled: true,
          minGap: Duration(minutes: 1),
          child: SizedBox(),
        ),
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(rescans, 0, reason: 'the startup scan just ran');
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: const ResumeRescan(
          enabled: true,
          minGap: Duration.zero,
          child: SizedBox(key: Key('again')),
        ),
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(rescans, 1);
    // Not enabled (desktop): nothing.
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: const ResumeRescan(
          enabled: false,
          minGap: Duration.zero,
          child: SizedBox(key: Key('off')),
        ),
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(rescans, 1);
  });
}

final class _CountingActions extends LibraryActions {
  _CountingActions(super.ref, this.onRescan);

  final void Function() onRescan;

  @override
  Future<void> rescanAll() async => onRescan();
}
