import 'package:boooookkkss/features/annotations/export_target.dart';
import 'package:data/data.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const tree =
    'content://com.android.externalstorage.documents/tree/primary%3ADocuments%2FVault';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('boooookkkss/saf');
  late List<MethodCall> calls;
  late bool granted;
  late AppDatabase db;

  setUp(() {
    calls = [];
    granted = true;
    db = AppDatabase.inMemory();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return switch (call.method) {
            'pickTree' => {'uri': tree, 'name': 'Vault'},
            'hasWriteGrant' => granted,
            _ => null,
          };
        });
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await db.close();
  });

  test('pick asks for a writable tree and remembers it', () async {
    final folder = SafExportFolder(settings: db.settings);
    expect(await folder.current(), isNull);
    final target = (await folder.pick())!;
    expect(calls.first.method, 'pickTree');
    expect(calls.first.arguments, {'write': true});
    expect(target.label, 'Documents/Vault');
    expect(await db.settings.get(SettingsKeys.annotationsExportFolder), tree);
    expect((await folder.current())!.label, 'Documents/Vault');
  });

  test('a revoked grant means no folder', () async {
    await db.settings.put(SettingsKeys.annotationsExportFolder, tree);
    granted = false;
    expect(await SafExportFolder(settings: db.settings).current(), isNull);
    expect(calls.single.method, 'hasWriteGrant');
    expect(calls.single.arguments, {'uri': tree});
  });

  test('write sends the name and the content', () async {
    await SafExportTarget(tree).write('Emma.md', '# Emma\n');
    expect(calls.single.method, 'writeFile');
    expect(calls.single.arguments, {
      'uri': tree,
      'name': 'Emma.md',
      'content': '# Emma\n',
    });
  });

  test('labels', () {
    expect(
      SafExportTarget(
        'content://com.android.externalstorage.documents/tree/primary%3A',
      ).label,
      'Storage',
    );
    expect(
      SafExportTarget(
        'content://com.android.externalstorage.documents/tree/1A2B-3C4D%3ABooks',
      ).label,
      'Books',
    );
  });
}
