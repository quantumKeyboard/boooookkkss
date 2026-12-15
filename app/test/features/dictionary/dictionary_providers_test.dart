import 'dart:async';

import 'package:boooookkkss/features/dictionary/dictionary_providers.dart';
import 'package:dictionary/dictionary.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final class FakeDictionary implements Dictionary {
  FakeDictionary(this.name);
  final String name;
  var closed = false;

  @override
  Future<void> close() async => closed = true;

  @override
  Future<Map<String, Set<String>>> lemmas(Iterable<String> words) async => {};

  @override
  Future<Entry?> lookup(String word) async =>
      Entry(word: name, queried: word, senses: const []);
}

final class FakeStore implements DictionaryStore {
  FakeStore([this.current = const NotInstalled()]);

  DictionaryStatus current;
  final controller = StreamController<DictionaryStatus>.broadcast();
  final opened = <FakeDictionary>[];
  var installs = 0;
  Object? installError;

  void set(DictionaryStatus s) {
    current = s;
    controller.add(s);
  }

  @override
  Future<DictionaryStatus> status() async => current;

  @override
  Stream<DictionaryStatus> get changes => controller.stream;

  @override
  Future<void> install({void Function(int, int?)? onProgress}) async {
    installs++;
    set(const Downloading(5, 10));
    if (installError != null) {
      set(const Failed('network', 'offline'));
      throw installError!;
    }
    set(const Ready('/db/wordnet.db', bundled: false));
  }

  @override
  Future<Dictionary> open() async {
    final d = FakeDictionary((current as Ready).path);
    opened.add(d);
    return d;
  }

  @override
  Future<void> remove() async => set(const NotInstalled());
}

void main() {
  late FakeStore store;
  late ProviderContainer container;

  ProviderContainer make(FakeStore s) {
    final c = ProviderContainer(
      overrides: [dictionaryStoreProvider.overrideWith((ref) async => s)],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    store = FakeStore();
    container = make(store);
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  test(
    'status follows the store: not installed, downloading, ready, failed',
    () async {
      final seen = <DictionaryStatus>[];
      container.listen(
        dictionaryStatusProvider,
        (_, next) => next.whenData(seen.add),
        fireImmediately: true,
      );
      await settle();
      expect(seen.last, isA<NotInstalled>());
      store.set(const Downloading(1, 4));
      await settle();
      expect(seen.last, isA<Downloading>());
      store.set(const Ready('/x.db', bundled: true));
      await settle();
      expect(seen.last, isA<Ready>());
      store.set(const Failed('checksum'));
      await settle();
      expect((seen.last as Failed).reason, 'checksum');
    },
  );

  test(
    'the dictionary is null until a database is ready, then opens it',
    () async {
      container.listen(dictionaryProvider, (_, _) {});
      expect(await container.read(dictionaryProvider.future), isNull);
      store.set(const Downloading(1, 2));
      await settle();
      expect(await container.read(dictionaryProvider.future), isNull);
      store.set(const Ready('/db/a.db', bundled: false));
      await settle();
      final d = await container.read(dictionaryProvider.future);
      expect(d, isNotNull);
      expect((await d!.lookup('x'))!.word, '/db/a.db');
      expect(store.opened, hasLength(1));
    },
  );

  test('progress updates do not reopen the database', () async {
    store = FakeStore(const Ready('/db/a.db', bundled: false));
    container = make(store);
    container.listen(dictionaryProvider, (_, _) {});
    await container.read(dictionaryProvider.future);
    store.set(const Ready('/db/a.db', bundled: false));
    await settle();
    expect(store.opened, hasLength(1));
  });

  test('removing the database closes the dictionary', () async {
    store = FakeStore(const Ready('/db/a.db', bundled: false));
    container = make(store);
    container.listen(dictionaryProvider, (_, _) {});
    await container.read(dictionaryProvider.future);
    final first = store.opened.single;
    await store.remove();
    await settle();
    expect(first.closed, isTrue);
    expect(await container.read(dictionaryProvider.future), isNull);
  });

  test('install runs the store install and the dictionary appears', () async {
    container.listen(dictionaryProvider, (_, _) {});
    await container.read(dictionaryProvider.future);
    await container.read(dictionaryInstallProvider)();
    await settle();
    expect(store.installs, 1);
    expect(await container.read(dictionaryProvider.future), isNotNull);
  });

  test('a failed install throws to the caller and shows as Failed', () async {
    store.installError = const DictionaryDownloadFailed('network', 'offline');
    container.listen(dictionaryStatusProvider, (_, _) {});
    await expectLater(
      container.read(dictionaryInstallProvider)(),
      throwsA(isA<DictionaryDownloadFailed>()),
    );
    await settle();
    expect(container.read(dictionaryStatusProvider).value, isA<Failed>());
  });

  group('bundledDictionaryFile', () {
    test('Windows: next to the executable, under data/wordnet', () {
      final f = bundledDictionaryFile(
        executable: r'C:\Apps\boooookkkss\boooookkkss.exe',
        windows: true,
      );
      expect(
        f!.path.replaceAll(r'\', '/'),
        'C:/Apps/boooookkkss/data/wordnet/wordnet-3.0.db',
      );
    });

    test('other platforms have no bundled copy', () {
      expect(
        bundledDictionaryFile(executable: '/x/app', windows: false),
        isNull,
      );
    });
  });
}
