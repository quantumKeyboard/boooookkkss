import 'package:annotations/annotations.dart';
import 'package:domain/domain.dart';
import 'package:test/test.dart';

const bookId = '01ab-book';

Anchor at(int c, int o) => Anchor(bookId: bookId, chapter: c, offset: o);

Annotation ann(
  String id,
  AnnotationKind kind,
  int chapter,
  int start,
  int end,
  String quote, {
  String? note,
  HighlightColor color = HighlightColor.yellow,
}) => Annotation(
  id: id,
  bookId: bookId,
  kind: kind,
  range: TextRange(
    start: at(chapter, start),
    end: at(chapter, end),
    quote: quote,
  ),
  color: color,
  note: note,
  createdAt: DateTime.utc(2026, 12, 14, 9),
  updatedAt: DateTime.utc(2026, 12, 14, 9),
);

const book = ExportBook(
  id: bookId,
  title: 'Pride and "Prejudice"',
  author: 'Jane Austen',
  tags: ['classics', 'to discuss'],
  format: BookFormat.epub,
);

String location(Anchor a) => 'Chapter ${a.chapter + 1}';

void main() {
  final now = DateTime.utc(2026, 12, 15, 10, 30);

  test('frontmatter, then highlights and notes grouped by location, then '
      'bookmarks', () {
    final md = renderMarkdown(
      book,
      [
        ann('b1', AnnotationKind.bookmark, 2, 10, 10, 'After the ball'),
        ann(
          'n1',
          AnnotationKind.note,
          0,
          50,
          60,
          'a single man',
          note: 'Funny.\nVery.',
          color: HighlightColor.green,
        ),
        ann(
          'h1',
          AnnotationKind.highlight,
          0,
          3,
          40,
          'It is a truth\nuniversally acknowledged',
        ),
        ann('h2', AnnotationKind.highlight, 1, 0, 5, '# not a heading'),
      ],
      location: location,
      now: now,
    );
    expect(md, '''
---
title: "Pride and \\"Prejudice\\""
author: "Jane Austen"
tags: ["classics", "to discuss"]
book_id: "01ab-book"
format: epub
exported: 2026-12-15T10:30:00.000Z
highlights: 2
notes: 1
bookmarks: 1
---

# Pride and "Prejudice"

*Jane Austen*

## Highlights and notes

### Chapter 1

> It is a truth
>
> universally acknowledged

*yellow · 2026-12-14*

> a single man

Funny.
Very.

*green · note · 2026-12-14*

### Chapter 2

> \\# not a heading

*yellow · 2026-12-14*

## Bookmarks

- Chapter 3 — “After the ball…”
''');
  });

  test('a book with nothing yet still has its frontmatter and title', () {
    final md = renderMarkdown(
      const ExportBook(id: 'x', title: 'Emma', format: BookFormat.pdf),
      const [],
      location: location,
      now: now,
    );
    expect(
      md,
      contains('highlights: 0\nnotes: 0\nbookmarks: 0\n---\n\n# Emma\n'),
    );
    expect(md, contains('author: ""'));
    expect(md, contains('tags: []'));
    expect(md, isNot(contains('added:')));
    expect(
      renderMarkdown(
        ExportBook(
          id: 'x',
          title: 'Emma',
          format: BookFormat.pdf,
          addedAt: DateTime.utc(2025, 1, 2),
        ),
        const [],
        location: location,
        now: now,
      ),
      contains('format: pdf\nadded: 2025-01-02\n'),
    );
    expect(md, isNot(contains('## Bookmarks')));
    expect(md, contains('_No highlights yet._'));
  });

  group('displayQuote', () {
    test('drops spaces between Han and Kana characters', () {
      expect(displayQuote('日本 語の 本'), '日本語の本');
      expect(displayQuote('カタ カナ'), 'カタカナ');
      expect(displayQuote('漢字、 かな'), '漢字、かな');
    });
    test('keeps spaces in Latin, Korean and Thai text and at script edges', () {
      expect(displayQuote('hello world'), 'hello world');
      expect(displayQuote('한국어 문장'), '한국어 문장');
      expect(displayQuote('สวัสดี ครับ'), 'สวัสดี ครับ');
      expect(displayQuote('日本 Japan'), '日本 Japan');
    });
    test('keeps line breaks', () {
      expect(displayQuote('日本\n語'), '日本\n語');
    });
  });

  group('exportFileName', () {
    test('safe for Windows, Android and Obsidian', () {
      expect(
        exportFileName(
          const ExportBook(
            id: 'i',
            title: 'A/B: C? "D" <E>|*',
            format: BookFormat.epub,
          ),
        ),
        'A B C D E.md',
      );
      expect(
        exportFileName(
          const ExportBook(id: 'i', title: 'CON', format: BookFormat.epub),
        ),
        'CON_.md',
      );
      expect(
        exportFileName(
          const ExportBook(id: 'i', title: '  ...  ', format: BookFormat.epub),
        ),
        'Untitled.md',
      );
      expect(
        exportFileName(
          ExportBook(id: 'i', title: 'x' * 300, format: BookFormat.epub),
        ).length,
        lessThanOrEqualTo(123),
      );
      expect(
        exportFileName(
          const ExportBook(
            id: 'i',
            title: 'Trailing dot.',
            format: BookFormat.epub,
          ),
        ),
        'Trailing dot.md',
      );
    });
    test('a taken name adds the author, then the id', () {
      const b = ExportBook(
        id: '0123456789abcdef',
        title: 'Emma',
        author: 'Jane Austen',
        format: BookFormat.epub,
      );
      expect(exportFileName(b, taken: {'emma.md'}), 'Emma - Jane Austen.md');
      expect(
        exportFileName(b, taken: {'emma.md', 'emma - jane austen.md'}),
        'Emma (01234567).md',
      );
    });
  });
}
