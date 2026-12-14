import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Writes a library of tiny, valid, distinct books into [root] for tests (never committed): [epubs] EPUBs and
/// [pdfs] PDFs spread over nested folders. Returns the number of files written.
int generateLibrary(Directory root, {int epubs = 700, int pdfs = 300}) {
  final total = epubs + pdfs;
  final folders = <String>[
    for (var a = 0; a < 5; a++) ...[
      'Shelf $a',
      for (var b = 0; b < 4; b++) 'Shelf $a/Sub $b',
      'Shelf $a/Sub 0/Deep',
    ],
  ];
  for (var i = 0; i < total; i++) {
    final isEpub = i < epubs;
    final folder = folders[i % folders.length];
    final name = 'Book ${i.toString().padLeft(4, '0')}';
    final file = File('${root.path}/$folder/$name.${isEpub ? 'epub' : 'pdf'}')
      ..createSync(recursive: true);
    file.writeAsBytesSync(isEpub ? tinyEpub(name, i) : tinyPdf(name, i));
  }
  return total;
}

/// A minimal valid EPUB (stored zip) whose text and metadata carry [title].
Uint8List tinyEpub(String title, int seed) {
  final colour = (seed * 2654435761) & 0xFFFFFF;
  final hex = colour.toRadixString(16).padLeft(6, '0');
  final files = <String, String>{
    'mimetype': 'application/epub+zip',
    'META-INF/container.xml':
        '<?xml version="1.0"?><container version="1.0" '
        'xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles>'
        '<rootfile full-path="OEBPS/content.opf" '
        'media-type="application/oebps-package+xml"/></rootfiles></container>',
    'OEBPS/content.opf':
        '<?xml version="1.0"?><package xmlns="http://www.idpf.org/2007/opf" '
        'version="2.0" unique-identifier="id"><metadata '
        'xmlns:dc="http://purl.org/dc/elements/1.1/">'
        '<dc:title>$title</dc:title><dc:creator>Author ${seed % 37}</dc:creator>'
        '<dc:identifier id="id">gen-$seed</dc:identifier><dc:language>en</dc:language>'
        '</metadata><manifest><item id="c1" href="c1.xhtml" '
        'media-type="application/xhtml+xml"/></manifest>'
        '<spine><itemref idref="c1"/></spine></package>',
    'OEBPS/c1.xhtml':
        '<?xml version="1.0" encoding="utf-8"?><html xmlns="http://www.w3.org/1999/xhtml">'
        '<head><title>$title</title></head><body style="background:#$hex">'
        '<h1>$title</h1><p>${'Generated text for $title. ' * 20}</p></body></html>',
  };
  return _storedZip(files);
}

/// A one-page PDF with [title] on it.
Uint8List tinyPdf(String title, int seed) {
  final out = BytesBuilder();
  final offsets = <int>[];
  void add(String s) => out.add(latin1.encode(s));
  add('%PDF-1.4\n');
  final stream = 'BT /F1 24 Tf 72 700 Td ($title #$seed) Tj ET';
  final objs = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R '
        '/Resources << /Font << /F1 5 0 R >> >> >>',
    '<< /Length ${stream.length} >>\nstream\n$stream\nendstream',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];
  for (var i = 0; i < objs.length; i++) {
    offsets.add(out.length);
    add('${i + 1} 0 obj\n${objs[i]}\nendobj\n');
  }
  final xref = out.length;
  add('xref\n0 ${objs.length + 1}\n0000000000 65535 f \n');
  for (final o in offsets) {
    add('${o.toString().padLeft(10, '0')} 00000 n \n');
  }
  add(
    'trailer\n<< /Size ${objs.length + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n',
  );
  return out.takeBytes();
}

Uint8List _storedZip(Map<String, String> files) {
  final out = BytesBuilder();
  final central = BytesBuilder();
  var count = 0;
  for (final MapEntry(key: name, value: text) in files.entries) {
    final data = utf8.encode(text);
    final nameBytes = utf8.encode(name);
    final crc = _crc32(data);
    final offset = out.length;
    final local = ByteData(30)
      ..setUint32(0, 0x04034b50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint16(8, 0, Endian.little) // stored
      ..setUint32(14, crc, Endian.little)
      ..setUint32(18, data.length, Endian.little)
      ..setUint32(22, data.length, Endian.little)
      ..setUint16(26, nameBytes.length, Endian.little);
    out
      ..add(local.buffer.asUint8List())
      ..add(nameBytes)
      ..add(data);
    final cd = ByteData(46)
      ..setUint32(0, 0x02014b50, Endian.little)
      ..setUint16(4, 20, Endian.little)
      ..setUint16(6, 20, Endian.little)
      ..setUint32(16, crc, Endian.little)
      ..setUint32(20, data.length, Endian.little)
      ..setUint32(24, data.length, Endian.little)
      ..setUint16(28, nameBytes.length, Endian.little)
      ..setUint32(42, offset, Endian.little);
    central
      ..add(cd.buffer.asUint8List())
      ..add(nameBytes);
    count++;
  }
  final cdOffset = out.length;
  final cdBytes = central.takeBytes();
  out.add(cdBytes);
  final end = ByteData(22)
    ..setUint32(0, 0x06054b50, Endian.little)
    ..setUint16(8, count, Endian.little)
    ..setUint16(10, count, Endian.little)
    ..setUint32(12, cdBytes.length, Endian.little)
    ..setUint32(16, cdOffset, Endian.little);
  out.add(end.buffer.asUint8List());
  return out.takeBytes();
}

final List<int> _crcTable = () {
  final t = List<int>.filled(256, 0);
  for (var n = 0; n < 256; n++) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
    t[n] = c;
  }
  return t;
}();

int _crc32(List<int> data) {
  var c = 0xFFFFFFFF;
  for (final b in data) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >> 8);
  }
  return c ^ 0xFFFFFFFF;
}
