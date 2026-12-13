// Search and outline against libreader's test build, whose live counters catch leaked hit and outline
// buffers. Builds it on first run (cmake), hence the long timeout.
@Timeout(Duration(minutes: 15))
library;

import 'dart:convert';
import 'dart:io';

import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reader_ffi/reader_ffi.dart';
import 'package:reader_ffi/src/native_library.dart';

import 'support/host_libreader.dart';
import 'support/native_counts.dart';

const _none = (pixelBuffers: 0, jobs: 0, docs: 0, textBuffers: 0);

Matcher _readerError(ReaderError e) =>
    throwsA(isA<ReaderException>().having((x) => x.error, 'error', e));

LayoutParams _layout(double font, {String? css}) => LayoutParams(
  pageWidthPt: 400,
  pageHeightPt: 600,
  fontSizePt: font,
  userCss: css,
);

/// Lower case, whitespace runs as one space.
String _loose(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

void main() {
  late ReaderEngine engine;
  late NativeCounter counts;
  final expected =
      (jsonDecode(File('${fixturesDir.path}/expected.json').readAsStringSync())
              as Map<String, Object?>)['files']!
          as Map<String, Object?>;

  Future<BookDocument> open(String name) async {
    final doc = await engine.open('${fixturesDir.path}/$name');
    addTearDown(doc.close);
    return doc;
  }

  Future<String> textAt(
    BookDocument doc,
    int chapter,
    int offset,
    int n,
  ) async {
    final len = await doc.chapterLength(chapter);
    return doc.chapterTextRange(chapter, offset, (offset + n).clamp(0, len));
  }

  setUpAll(() async {
    final dll = await buildHostLibreader(counting: true);
    debugLibreaderPath = dll;
    counts = NativeCounter(dll);
    engine = await ReaderEngine.start(workerThreads: 1);
  });

  tearDownAll(() => engine.dispose());

  // Every test leaves libreader holding nothing: every hit list and outline was freed.
  tearDown(() async => expect(await counts.settle(_none), _none));

  group('search finds every expected.json phrase', () {
    for (final MapEntry(key: name, value: spec) in expected.entries) {
      final e = spec! as Map<String, Object?>;
      final phrases = e['phrases'] as List<Object?>?;
      if (phrases == null || e['password'] != null) continue;
      test(name, () async {
        final doc = await open(name);
        for (final phrase in phrases.cast<String>()) {
          final hits = await doc.search(phrase);
          expect(hits, isNotEmpty, reason: phrase);
          for (final h in hits) {
            final text = await doc.chapterTextRange(h.chapter, h.start, h.end);
            expect(_loose(text), _loose(phrase));
          }
          expect(await doc.search(phrase.toUpperCase()), hits);
        }
      });
    }
  });

  test('search: maxHits, no overlaps, empty and bad queries', () async {
    final doc = await open('alice-in-wonderland.epub');
    final alice = await doc.search('alice', maxHits: 50);
    expect(alice, hasLength(50));
    for (var i = 1; i < alice.length; i++) {
      final (a, b) = (alice[i - 1], alice[i]);
      expect(
        b.chapter > a.chapter || (b.chapter == a.chapter && b.start >= a.end),
        isTrue,
        reason: '$a then $b',
      );
      expect(b.end - b.start, 5);
    }
    expect(await doc.search('alice', maxHits: 3), alice.take(3).toList());
    expect(await doc.search(''), isEmpty);
    expect(await doc.search('   '), isEmpty);
    expect(await doc.search('zzqxzzq'), isEmpty);
    await expectLater(
      doc.search('alice', maxHits: 0),
      _readerError(ReaderError.argument),
    );
  });

  test('search hits do not depend on the layout', () async {
    final doc = await open('alice-in-wonderland.epub');
    await doc.layout(_layout(12));
    final a = await doc.search('rabbit');
    await doc.layout(_layout(22, css: 'body { line-height: 1.7; }'));
    expect(await doc.search('rabbit'), a);
    expect(a, isNotEmpty);
  });

  test('outline of the PDF fixture: titles, levels, targets', () async {
    final doc = await open('text-outline.pdf');
    final want =
        ((expected['text-outline.pdf']! as Map<String, Object?>)['outline']!
                as List<Object?>)
            .cast<String>();
    final outline = await doc.outline(bookId: 'book-1');
    expect([for (final e in outline) e.title], want);
    expect([for (final e in outline) e.level], everyElement(0));
    expect([for (final e in outline) e.target.bookId], everyElement('book-1'));
    for (final e in outline) {
      final t = e.target;
      final at = await textAt(doc, t.chapter, t.offset, e.title.length);
      expect(_loose(at), _loose(e.title), reason: '$e');
    }
  });

  test(
    'outline of an EPUB has entries and is the same in every layout',
    () async {
      final doc = await open('alice-in-wonderland.epub');
      await doc.layout(_layout(12));
      final a = await doc.outline(bookId: 'b');
      await doc.layout(_layout(22, css: 'body { margin: 0 1.5em; }'));
      final b = await doc.outline(bookId: 'b');
      expect(a, hasLength(greaterThan(3)));
      expect(b, a);
      final chapter1 = a.firstWhere(
        (OutlineItem e) => e.title.startsWith('CHAPTER I.'),
      );
      expect(
        await textAt(doc, chapter1.target.chapter, chapter1.target.offset, 10),
        'CHAPTER I.',
      );
    },
  );

  test('no outline is an empty list', () async {
    final doc = await open('comic.cbz');
    expect(await doc.outline(bookId: 'b'), isEmpty);
  });

  test(
    'search and outline throw StateError synchronously once closed',
    () async {
      final doc = await open('text-outline.pdf');
      await doc.close();
      expect(() => doc.search('lamp'), throwsStateError);
      expect(() => doc.outline(bookId: 'b'), throwsStateError);
    },
  );
}
