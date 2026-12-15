import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dictionary/builder.dart';
import 'package:dictionary/dictionary.dart';
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  late Uint8List goodGz;
  late String goodSha;
  late HttpServer server;
  var requests = 0;
  // What the server does for the next request.
  late Future<void> Function(HttpRequest) handler;

  Future<void> serveGood(HttpRequest r) async {
    r.response.headers.contentLength = goodGz.length;
    r.response.add(goodGz);
    await r.response.close();
  }

  setUpAll(() async {
    tmp = Directory.systemTemp.createTempSync('wn_store_');
    final db = File('${tmp.path}/fixture.db');
    await buildWordNetDb(
      wordnetDict: Directory('test/data/dict'),
      output: db,
      licenseText: 'sample',
    );
    goodGz = Uint8List.fromList(gzip.encode(db.readAsBytesSync()));
    goodSha = sha256.convert(goodGz).toString();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) {
      requests++;
      handler(r);
    });
  });
  tearDownAll(() async {
    await server.close(force: true);
    tmp.deleteSync(recursive: true);
  });

  late Directory dir;
  setUp(() {
    requests = 0;
    handler = serveGood;
    dir = Directory('${tmp.path}/case_${DateTime.now().microsecondsSinceEpoch}')
      ..createSync();
  });

  WordNetManifest manifest({String? sha, int? size}) => WordNetManifest(
    url: 'http://127.0.0.1:${server.port}/wordnet-3.0.db.gz',
    sha256: sha ?? goodSha,
    size: size ?? goodGz.length,
  );

  FileDictionaryStore store({File? bundled, WordNetManifest? m}) =>
      FileDictionaryStore(
        installDir: Directory('${dir.path}/app/wordnet'),
        bundledDb: bundled,
        manifest: m ?? manifest(),
      );

  File installedFile() => File('${dir.path}/app/wordnet/wordnet-3.0.db');

  File bundledCopy() {
    final f = File('${dir.path}/bundle/wordnet-3.0.db');
    f.parent.createSync(recursive: true);
    f.writeAsBytesSync(gzip.decode(goodGz));
    return f;
  }

  test('nothing installed → notInstalled, open throws', () async {
    final s = store();
    expect(await s.status(), isA<NotInstalled>());
    await expectLater(s.open(), throwsA(isA<DictionaryUnavailable>()));
  });

  test('install downloads, verifies, unpacks and opens', () async {
    final s = store();
    final seen = <DictionaryStatus>[];
    final sub = s.changes.listen(seen.add);
    final progress = <int>[];
    await s.install(onProgress: (received, total) => progress.add(received));
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();

    final st = await s.status();
    expect(st, isA<Ready>());
    expect((st as Ready).bundled, isFalse);
    expect(File(st.path).existsSync(), isTrue);
    expect(progress, isNotEmpty);
    expect(progress.last, goodGz.length);
    expect(seen.whereType<Downloading>(), isNotEmpty);
    expect(seen.last, isA<Ready>());
    final d = await s.open();
    expect((await d.lookup('mice'))!.word, 'mouse');
    await d.close();
    // no leftovers
    expect(
      Directory('${dir.path}/app/wordnet')
          .listSync()
          .map((e) => e.path.split(RegExp(r'[\\/]')).last),
      ['wordnet-3.0.db'],
    );
  });

  test('a wrong checksum installs nothing and says so', () async {
    handler = (r) async {
      final bad = Uint8List.fromList(goodGz)..[goodGz.length ~/ 2] ^= 0xFF;
      r.response.headers.contentLength = bad.length;
      r.response.add(bad);
      await r.response.close();
    };
    final s = store();
    await expectLater(
      s.install(),
      throwsA(
        isA<DictionaryDownloadFailed>().having(
          (e) => e.reason,
          'reason',
          'checksum',
        ),
      ),
    );
    expect(installedFile().existsSync(), isFalse);
    expect(Directory('${dir.path}/app/wordnet').listSync(), isEmpty);
    final st = await s.status();
    expect(st, isA<Failed>());
    expect((st as Failed).reason, 'checksum');
    await expectLater(s.open(), throwsA(isA<DictionaryUnavailable>()));
  });

  test(
    'a download cut short fails as a network error and leaves nothing',
    () async {
      handler = (r) async {
        final socket = await r.response.detachSocket(writeHeaders: false);
        socket.add(
          'HTTP/1.1 200 OK\r\ncontent-length: ${goodGz.length}\r\n\r\n'
              .codeUnits,
        );
        socket.add(goodGz.sublist(0, goodGz.length ~/ 3));
        await socket.flush();
        socket.destroy();
      };
      final s = store();
      await expectLater(
        s.install(),
        throwsA(
          isA<DictionaryDownloadFailed>().having(
            (e) => e.reason,
            'reason',
            'network',
          ),
        ),
      );
      expect(Directory('${dir.path}/app/wordnet').listSync(), isEmpty);
      expect(installedFile().existsSync(), isFalse);
    },
  );

  test('a 404 is a network error', () async {
    handler = (r) async {
      r.response.statusCode = 404;
      await r.response.close();
    };
    await expectLater(
      store().install(),
      throwsA(
        isA<DictionaryDownloadFailed>()
            .having((e) => e.reason, 'reason', 'network')
            .having((e) => e.toString(), 'text', contains('404')),
      ),
    );
  });

  test('an unreachable server is a network error', () async {
    final m = WordNetManifest(
      url: 'http://127.0.0.1:1/nope.gz',
      sha256: goodSha,
      size: 1,
    );
    await expectLater(
      store(m: m).install(),
      throwsA(
        isA<DictionaryDownloadFailed>().having(
          (e) => e.reason,
          'reason',
          'network',
        ),
      ),
    );
  });

  test('after a failure, installing again works', () async {
    handler = (r) async {
      r.response.statusCode = 500;
      await r.response.close();
    };
    final s = store();
    await expectLater(s.install(), throwsA(isA<DictionaryDownloadFailed>()));
    expect(await s.status(), isA<Failed>());
    handler = serveGood;
    await s.install();
    expect(await s.status(), isA<Ready>());
  });

  test('two installs at once download once', () async {
    handler = (r) async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await serveGood(r);
    };
    final s = store();
    await Future.wait([s.install(), s.install()]);
    expect(requests, 1);
    expect(await s.status(), isA<Ready>());
  });

  test('install when ready does nothing', () async {
    final s = store();
    await s.install();
    expect(requests, 1);
    await s.install();
    expect(requests, 1);
  });

  test('the bundled copy is used in place, without a download', () async {
    final bundled = bundledCopy();
    final s = store(bundled: bundled);
    final st = await s.status();
    expect(st, isA<Ready>());
    expect((st as Ready).bundled, isTrue);
    expect(st.path, bundled.path);
    await s.install();
    expect(requests, 0);
    final d = await s.open();
    expect((await d.lookup('ran'))!.word, 'run');
    await d.close();
  });

  test('a valid installed copy wins over the bundled one', () async {
    final s = store(bundled: bundledCopy());
    installedFile().parent.createSync(recursive: true);
    installedFile().writeAsBytesSync(gzip.decode(goodGz));
    final st = await s.status() as Ready;
    expect(st.bundled, isFalse);
  });

  test(
    'a corrupt installed file is ignored and replaced by a download',
    () async {
      installedFile().parent.createSync(recursive: true);
      installedFile().writeAsStringSync('this is not a database');
      final s = store();
      expect(await s.status(), isA<NotInstalled>());
      await s.install();
      expect(requests, 1);
      final d = await s.open();
      expect((await d.lookup('mice'))!.word, 'mouse');
      await d.close();
    },
  );

  test('a corrupt installed file falls back to the bundled copy', () async {
    installedFile().parent.createSync(recursive: true);
    installedFile().writeAsStringSync('junk');
    final s = store(bundled: bundledCopy());
    expect(((await s.status()) as Ready).bundled, isTrue);
  });

  test('remove deletes the downloaded copy only', () async {
    final bundled = bundledCopy();
    final s = store(bundled: bundled);
    installedFile().parent.createSync(recursive: true);
    installedFile().writeAsBytesSync(gzip.decode(goodGz));
    await s.remove();
    expect(installedFile().existsSync(), isFalse);
    expect(bundled.existsSync(), isTrue);
    expect(((await s.status()) as Ready).bundled, isTrue);
    final plain = store();
    await plain.remove();
    expect(await plain.status(), isA<NotInstalled>());
  });
}
