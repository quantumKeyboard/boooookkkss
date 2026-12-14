import 'package:boooookkkss/features/annotations/annotation_verifier.dart';
import 'package:data/data.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

import '../reader/fakes.dart';

void main() {
  test('verifier repairs a moved range and reports a lost one', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    final book = await db.books.ensureOpened(
      partialHash: 'h',
      format: BookFormat.epub,
      localPath: '/x',
      sizeBytes: 1,
    );
    final doc = FakeBookDocument(
      text: (c) => c == 0 ? 'hello world foo bar baz' : 'x',
    );
    TextRange range(int s, int e, String q) => TextRange(
      start: Anchor(bookId: book.id, chapter: 0, offset: s),
      end: Anchor(bookId: book.id, chapter: 0, offset: e),
      quote: q,
      prefix: 'hello ',
      suffix: ' foo',
    );
    final moved = await db.annotations.add(
      bookId: book.id,
      kind: AnnotationKind.highlight,
      range: range(0, 5, 'world'),
    );
    final lost = await db.annotations.add(
      bookId: book.id,
      kind: AnnotationKind.highlight,
      range: range(12, 15, 'zebra'),
    );
    final orphans = <String>[];
    final v = AnnotationVerifier(
      doc: doc,
      repo: db.annotations,
      onOrphaned: orphans.add,
    );
    await v.ensure(0, await db.annotations.watchChapter(book.id, 0).first);
    final all = await db.annotations.watchBook(book.id).first;
    final m = all.firstWhere((a) => a.id == moved.id);
    expect((m.range.start.offset, m.range.end.offset), (6, 11));
    expect(orphans, [lost.id]);
  }, timeout: const Timeout(Duration(seconds: 30)));
}
