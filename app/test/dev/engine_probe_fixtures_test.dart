// The probe's fixture locator: the repo's fixtures/ when it can see them (Windows), else the
// fixtures bundled as dev assets, extracted to app storage (Android: no repo on the device).
import 'dart:io';

import 'package:boooookkkss/dev/engine_probe.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final class _FakeBundle extends CachingAssetBundle {
  _FakeBundle(this.assets);

  final Map<String, List<int>> assets;
  final loaded = <String>[];

  @override
  Future<ByteData> load(String key) async {
    loaded.add(key);
    final bytes = assets[key];
    if (bytes == null) throw StateError('no asset $key');
    return ByteData.sublistView(Uint8List.fromList(bytes));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every bundled fixture is a byte-exact copy of the repo fixture', () {
    for (final asset in probeBundledFixtures) {
      final name = asset.split('/').last;
      expect(
        File(asset).readAsBytesSync(),
        File('../fixtures/$name').readAsBytesSync(),
        reason: asset,
      );
    }
  });

  test('the repo fixtures win when they can be found', () async {
    final bundle = _FakeBundle({});
    final paths = await locateProbeFixtures(bundle: bundle);
    expect(paths, contains(endsWith('alice-in-wonderland.epub')));
    expect(paths.first, contains('fixtures'));
    expect(bundle.loaded, isEmpty);
  });

  test(
    'without the repo, bundled fixtures are extracted to a directory',
    () async {
      final dir = await Directory.systemTemp.createTemp('probe_test');
      addTearDown(() => dir.delete(recursive: true));
      final bundle = _FakeBundle({
        for (final (i, a) in probeBundledFixtures.indexed) a: [i, 1, 2, 3],
      });

      final paths = await locateProbeFixtures(
        bundle: bundle,
        searchRepo: false,
        extractTo: dir.path,
      );

      expect(paths, hasLength(probeBundledFixtures.length));
      expect(paths, orderedEquals([...paths]..sort()));
      for (final (i, a) in probeBundledFixtures.indexed) {
        final path = paths.singleWhere((p) => p.endsWith(a.split('/').last));
        expect(File(path).readAsBytesSync(), [i, 1, 2, 3]);
        expect(File(path).parent.path, dir.path);
      }
    },
  );
}
