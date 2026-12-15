// T613: the notes folder on a real Storage Access Framework tree. Android only, and the system folder picker has to be
// answered: run it with tool/android_saf_picker.sh (it taps "Use this folder" and "Allow" on the emulator):
//   bash tool/android_saf_picker.sh &
//   flutter test integration_test/saf_notes_test.dart -d emulator-5554 --dart-define=BK_SAF_PICK=true
import 'dart:io';

import 'package:boooookkkss/features/annotations/export_target.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _pick = bool.fromEnvironment('BK_SAF_PICK');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'subfolders are made; files are written, listed, read and deleted',
    (tester) async {
      const channel = MethodChannel('boooookkkss/saf');
      final picked = await channel.invokeMapMethod<String, String>('pickTree', {
        'write': true,
      });
      expect(picked, isNotNull, reason: 'the folder picker was not answered');
      final root = SafExportTarget(picked!['uri']!);

      final books = await root.subfolder('Books');
      final vocab = await root.subfolder('Vocabulary');
      expect(books.label, endsWith('/Books'));
      // Asking for a folder that is there finds it (no "Books (1)").
      await root.subfolder('Books');

      await books.write('a.md', '# A\n');
      await vocab.write('b.md', '# B\n');
      expect(await books.list(), ['a.md']);
      expect(await vocab.list(), ['b.md']);
      expect((await root.list()).contains('a.md'), isFalse);
      expect(await books.read('a.md'), '# A\n');
      expect(await vocab.read('b.md'), '# B\n');
      expect(await books.read('nope.md'), isNull);

      // Replacing a file truncates it, and non-ASCII text survives.
      await books.write('a.md', 'é✓\n');
      expect(await books.read('a.md'), 'é✓\n');

      await books.delete('a.md');
      await vocab.delete('b.md');
      await vocab.delete('b.md'); // already gone: not an error
      expect(await books.list(), isEmpty);
      expect(await vocab.list(), isEmpty);
      expect(await books.read('a.md'), isNull);

      await channel.invokeMethod<void>('release', {
        'uri': picked['uri'],
        'write': true,
      });
    },
    skip: !Platform.isAndroid || !_pick,
  );
}
