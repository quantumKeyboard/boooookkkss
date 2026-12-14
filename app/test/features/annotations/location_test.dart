import 'package:boooookkkss/features/annotations/location.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

Anchor a(int c, int o) => Anchor(bookId: 'b', chapter: c, offset: o);

void main() {
  final outline = [
    OutlineItem(level: 0, title: 'Chapter 1', target: a(1, 0)),
    OutlineItem(level: 1, title: ' Scene ', target: a(1, 500)),
    OutlineItem(level: 0, title: 'Chapter 2', target: a(3, 0)),
  ];
  test('the last outline entry at or before the anchor', () {
    expect(locationLabel(outline, a(1, 499), fixedLayout: false), 'Chapter 1');
    expect(locationLabel(outline, a(1, 500), fixedLayout: false), 'Scene');
    expect(locationLabel(outline, a(2, 0), fixedLayout: false), 'Scene');
    expect(locationLabel(outline, a(9, 0), fixedLayout: false), 'Chapter 2');
  });
  test('before any entry, or no outline', () {
    expect(locationLabel(outline, a(0, 3), fixedLayout: false), 'Part 1');
    expect(locationLabel(const [], a(4, 3), fixedLayout: true), 'p. 5');
    expect(
      locationLabel(outline, a(3, 3), fixedLayout: true),
      'Chapter 2 · p. 4',
    );
  });
}
