import 'dart:io';
import 'dart:isolate';

import 'package:design_system/design_system.dart';
import 'package:flutter/services.dart';

/// One bundled face of a reader font, registered with libreader under the CSS family [family].
final class ReaderFontFile {
  const ReaderFontFile(
    this.family,
    this.file, {
    this.bold = false,
    this.italic = false,
  });

  /// `ReaderFont.family`: the name `toUserCss` writes in `font-family`.
  final String family;

  /// File name in design_system's `assets/fonts/`.
  final String file;
  final bool bold;
  final bool italic;

  String get asset => 'packages/${BkFonts.package}/assets/fonts/$file';
}

/// The reader fonts' faces, as design_system's `pubspec.yaml` bundles them. Variable fonts are registered once
/// (MuPDF uses their default instance and synthesises bold).
const readerFontFiles = <ReaderFontFile>[
  ReaderFontFile(BkFonts.andadaPro, 'AndadaPro.ttf'),
  ReaderFontFile(BkFonts.andadaPro, 'AndadaPro-Italic.ttf', italic: true),
  ReaderFontFile(BkFonts.lora, 'Lora.ttf'),
  ReaderFontFile(BkFonts.lora, 'Lora-Italic.ttf', italic: true),
  ReaderFontFile(BkFonts.literata, 'Literata.ttf'),
  ReaderFontFile(BkFonts.literata, 'Literata-Italic.ttf', italic: true),
  ReaderFontFile(BkFonts.manrope, 'Manrope.ttf'),
  ReaderFontFile(BkFonts.raleway, 'Raleway.ttf'),
  ReaderFontFile(BkFonts.raleway, 'Raleway-Italic.ttf', italic: true),
  ReaderFontFile(BkFonts.openDyslexic, 'OpenDyslexic-Regular.otf'),
  ReaderFontFile(BkFonts.openDyslexic, 'OpenDyslexic-Bold.otf', bold: true),
  ReaderFontFile(BkFonts.openDyslexic, 'OpenDyslexic-Italic.otf', italic: true),
  ReaderFontFile(
    BkFonts.openDyslexic,
    'OpenDyslexic-Bold-Italic.otf',
    bold: true,
    italic: true,
  ),
];

/// Registers one font file (`ReaderEngine.registerFont` fits).
typedef RegisterFont = Future<void> Function({
  required String family,
  required String path,
  required bool bold,
  required bool italic,
});

/// Copies every reader font face from [bundle] into [cacheDir] (Android assets are not files; libreader reads
/// files) and registers it. A file that is already there with the right size is reused. File IO runs on a
/// background isolate.
Future<void> installReaderFonts({
  required RegisterFont register,
  required String cacheDir,
  required AssetBundle bundle,
}) async {
  for (final face in readerFontFiles) {
    final data = await bundle.load(face.asset);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    final path = '$cacheDir${Platform.pathSeparator}${face.file}';
    await Isolate.run(() => _writeIfChanged(path, bytes));
    await register(
      family: face.family,
      path: path,
      bold: face.bold,
      italic: face.italic,
    );
  }
}

void _writeIfChanged(String path, Uint8List bytes) {
  final file = File(path);
  if (file.existsSync() && file.lengthSync() == bytes.length) return;
  file.parent.createSync(recursive: true);
  final tmp = File('$path.tmp')..writeAsBytesSync(bytes, flush: true);
  tmp.renameSync(path);
}
