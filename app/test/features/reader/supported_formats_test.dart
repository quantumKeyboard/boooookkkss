import 'package:boooookkkss/features/reader/supported_formats.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

DocInfo _info(BookFormat format) => DocInfo(
  format: format,
  reflowable: true,
  chapterCount: 1,
  pageCount: 1,
  hasTextLayer: true,
);

void main() {
  test('TXT books are refused (ADR 0011)', () {
    expect(
      () => refuseUnsupported(_info(BookFormat.txt)),
      throwsA(
        isA<UnsupportedFormatException>().having(
          (e) => e.format,
          'format',
          BookFormat.txt,
        ),
      ),
    );
  });

  test('every other format the engine opens is accepted', () {
    for (final f in BookFormat.values.where((f) => f != BookFormat.txt)) {
      refuseUnsupported(_info(f));
    }
  });
}
