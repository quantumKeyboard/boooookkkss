// Books for the integration tests that also run on Android, where the repo's fixtures/ is not on the device:
// a small EPUB (five chapters with an NCX table of contents) and a PDF (text and an image), generated here.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// A word every generated EPUB chapter contains (for search).
const generatedEpubWord = 'lighthouse';

/// Chapter titles of the generated EPUB, in order (its table of contents).
const generatedEpubChapters = [
  'One: The Keeper',
  'Two: The Letter',
  'Three: The Storm',
  'Four: The Mainland',
  'Five: The Last Light',
];

/// Where a book for the tests comes from: the repo's fixture when the repo is on this machine (Windows), else
/// a generated file written to [dir]. `--dart-define=BK_GENERATED=true` uses the generated books everywhere.
String testBook(Directory dir, {required bool epub}) {
  // `--dart-define=BK_FIXTURES=<dir>` points at fixtures copied to the device. On the emulator
  // /data/local/tmp survives the reinstall each run does and the app can read it:
  //   adb shell mkdir -p /data/local/tmp/bk_fixtures
  //   adb push fixtures/pride-and-prejudice.epub fixtures/text-outline.pdf /data/local/tmp/bk_fixtures/
  //   adb shell chmod -R a+rX /data/local/tmp/bk_fixtures
  const fixtures = String.fromEnvironment('BK_FIXTURES');
  final repo = Directory(
    fixtures.isNotEmpty
        ? fixtures
        : '${Directory.current.parent.path}/fixtures',
  );
  final name = epub ? 'pride-and-prejudice.epub' : 'text-outline.pdf';
  const generated = bool.fromEnvironment('BK_GENERATED');
  if (!generated && File('${repo.path}/$name').existsSync()) {
    return '${repo.path}/$name';
  }
  final file = File('${dir.path}/generated.${epub ? 'epub' : 'pdf'}');
  file.writeAsBytesSync(epub ? generatedEpub() : utf8.encode(generatedPdf()));
  return file.path;
}

/// Whether [path] is the generated EPUB (not P&P).
bool isGenerated(String path) => path.contains('generated.');

/// The word to search for and how many chapters the TOC has at least, for the book at [path].
({String word, int tocAtLeast}) expectationsFor(String path) =>
    isGenerated(path)
    ? (word: generatedEpubWord, tocAtLeast: generatedEpubChapters.length)
    : (word: 'Netherfield', tocAtLeast: 60);

/// The generated EPUB; [extra] is added as a sentence at the start of the first paragraph of every chapter.
Uint8List generatedEpub({String extra = ''}) {
  String chapter(int i) {
    final title = generatedEpubChapters[i];
    final paragraphs = [
      for (var p = 0; p < 40; p++)
        '<p>Paragraph ${p + 1} of chapter ${i + 1}. ${p == 0 ? extra : ''} The keeper climbed the stairs of the $generatedEpubWord '
            'as the evening came in from the sea, counting the steps and the gulls and the boats that were '
            'late, and wrote in the log what the wind had done that day and what it might do tomorrow.</p>',
    ];
    return '<?xml version="1.0" encoding="utf-8"?>\n'
        '<html xmlns="http://www.w3.org/1999/xhtml"><head><title>$title</title></head>'
        '<body><h1 id="c${i + 1}">$title</h1>${paragraphs.join()}</body></html>';
  }

  final n = generatedEpubChapters.length;
  final files = <String, String>{
    'mimetype': 'application/epub+zip',
    'META-INF/container.xml':
        '<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">'
        '<rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>'
        '</rootfiles></container>',
    'OEBPS/content.opf':
        '<?xml version="1.0" encoding="utf-8"?>'
        '<package xmlns="http://www.idpf.org/2007/opf" version="2.0" unique-identifier="id">'
        '<metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>The Lighthouse Log</dc:title>'
        '<dc:creator>Test Writer</dc:creator><dc:identifier id="id">bk-generated-1</dc:identifier>'
        '<dc:language>en</dc:language></metadata><manifest>'
        '<item id="ncx" href="toc.ncx" media-type="application/x-dtbncx+xml"/>'
        '${[for (var i = 0; i < n; i++) '<item id="c${i + 1}" href="c${i + 1}.xhtml" media-type="application/xhtml+xml"/>'].join()}'
        '</manifest><spine toc="ncx">'
        '${[for (var i = 0; i < n; i++) '<itemref idref="c${i + 1}"/>'].join()}'
        '</spine></package>',
    'OEBPS/toc.ncx':
        '<?xml version="1.0" encoding="utf-8"?>'
        '<ncx xmlns="http://www.daisy.org/z3986/2005/ncx/" version="2005-1"><head/>'
        '<docTitle><text>The Lighthouse Log</text></docTitle><navMap>'
        '${[for (var i = 0; i < n; i++) '<navPoint id="n${i + 1}" playOrder="${i + 1}"><navLabel><text>${generatedEpubChapters[i]}</text></navLabel><content src="c${i + 1}.xhtml#c${i + 1}"/></navPoint>'].join()}'
        '</navMap></ncx>',
    for (var i = 0; i < n; i++) 'OEBPS/c${i + 1}.xhtml': chapter(i),
  };
  return _storedZip({
    for (final e in files.entries) e.key: utf8.encode(e.value),
  });
}

/// A 400 × 400 pt page: "HELLO" in black Helvetica 72 (glyphs at about x 20–250, y 48–100, top-left
/// coordinates) and a red image at (220, 220)–(380, 380).
String generatedPdf() {
  const content =
      'BT /F1 72 Tf 20 300 Td (HELLO) Tj ET q 160 0 0 160 220 20 cm /Im1 Do Q';
  return '%PDF-1.4\n'
      '1 0 obj <</Type /Catalog /Pages 2 0 R>> endobj\n'
      '2 0 obj <</Type /Pages /Kids [3 0 R] /Count 1>> endobj\n'
      '3 0 obj <</Type /Page /Parent 2 0 R /MediaBox [0 0 400 400] /Contents 4 0 R'
      ' /Resources <</Font <</F1 6 0 R>> /XObject <</Im1 5 0 R>>>>>> endobj\n'
      '4 0 obj <</Length ${content.length}>> stream\n$content\nendstream endobj\n'
      '5 0 obj <</Type /XObject /Subtype /Image /Width 2 /Height 2 /ColorSpace /DeviceRGB /BitsPerComponent 8'
      ' /Filter /ASCIIHexDecode /Length 25>> stream\nFF0000FF0000FF0000FF0000>\nendstream endobj\n'
      '6 0 obj <</Type /Font /Subtype /Type1 /BaseFont /Helvetica>> endobj\n'
      'trailer <</Root 1 0 R>>\n%%EOF\n';
}

/// A [pages]-page US Letter PDF of body text, each page with a small image: long enough to scroll for 30 s.
/// MuPDF rebuilds the missing xref table.
String generatedLongPdf({int pages = 60}) {
  final objects = <String>[
    '<</Type /Catalog /Pages 2 0 R>>',
    '<</Type /Pages /Kids [${[for (var i = 0; i < pages; i++) '${5 + 2 * i} 0 R'].join(' ')}] /Count $pages>>',
    '<</Type /Font /Subtype /Type1 /BaseFont /Times-Roman>>',
    '<</Type /XObject /Subtype /Image /Width 2 /Height 2 /ColorSpace /DeviceRGB /BitsPerComponent 8'
        ' /Filter /ASCIIHexDecode /Length 25>> stream\n336699CC9933669933993366>\nendstream',
  ];
  for (var i = 0; i < pages; i++) {
    final text = StringBuffer('BT /F1 11 Tf 13 TL 72 740 Td ');
    for (var line = 0; line < 46; line++) {
      text.write(
        '(Page ${i + 1}, line ${line + 1}: the lighthouse keeper wrote the weather down twice a day.) Tj T* ',
      );
    }
    text.write('ET q 120 0 0 80 420 40 cm /Im1 Do Q');
    final content = text.toString();
    objects
      ..add(
        '<</Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents ${6 + 2 * i} 0 R'
        ' /Resources <</Font <</F1 3 0 R>> /XObject <</Im1 4 0 R>>>>>>',
      )
      ..add('<</Length ${content.length}>> stream\n$content\nendstream');
  }
  return '%PDF-1.4\n'
      '${[for (var i = 0; i < objects.length; i++) '${i + 1} 0 obj ${objects[i]} endobj\n'].join()}'
      'trailer <</Root 1 0 R>>\n%%EOF\n';
}

/// A zip of [entries] without compression (what EPUB wants for `mimetype`, and enough for the rest).
Uint8List _storedZip(Map<String, List<int>> entries) {
  final out = BytesBuilder();
  final central = BytesBuilder();
  var count = 0;
  for (final e in entries.entries) {
    final name = utf8.encode(e.key);
    final data = e.value;
    final crc = _crc32(data);
    final offset = out.length;
    void header(BytesBuilder b, {required bool local}) {
      final h = ByteData(local ? 30 : 46);
      var i = 0;
      void u32(int v) {
        h.setUint32(i, v, Endian.little);
        i += 4;
      }

      void u16(int v) {
        h.setUint16(i, v, Endian.little);
        i += 2;
      }

      u32(local ? 0x04034b50 : 0x02014b50);
      if (!local) u16(20); // version made by
      u16(20); // version needed
      u16(0); // flags
      u16(0); // stored
      u16(0); // time
      u16(0x21); // date: 1980-01-01
      u32(crc);
      u32(data.length);
      u32(data.length);
      u16(name.length);
      u16(0); // extra
      if (!local) {
        u16(0); // comment
        u16(0); // disk
        u16(0); // internal attributes
        u32(0); // external attributes
        u32(offset);
      }
      b
        ..add(h.buffer.asUint8List())
        ..add(name);
    }

    header(out, local: true);
    out.add(data);
    header(central, local: false);
    count++;
  }
  final centralStart = out.length;
  final centralBytes = central.takeBytes();
  out.add(centralBytes);
  final end = ByteData(22)
    ..setUint32(0, 0x06054b50, Endian.little)
    ..setUint16(8, count, Endian.little)
    ..setUint16(10, count, Endian.little)
    ..setUint32(12, centralBytes.length, Endian.little)
    ..setUint32(16, centralStart, Endian.little);
  out.add(end.buffer.asUint8List());
  return out.takeBytes();
}

final _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> data) {
  var c = 0xFFFFFFFF;
  for (final b in data) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >> 8);
  }
  return c ^ 0xFFFFFFFF;
}
