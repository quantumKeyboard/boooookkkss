import 'dart:io';

import 'package:boooookkkss/features/reader/reader_fonts.dart';
import 'package:design_system/design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every reader font has a regular face to register', () {
    for (final font in ReaderFonts.all) {
      expect(
        readerFontFiles.where(
          (f) => f.family == font.family && !f.bold && !f.italic,
        ),
        hasLength(1),
        reason: font.family,
      );
    }
  });

  test('installs each face as a file and registers it', () async {
    final dir = await Directory.systemTemp.createTemp('reader_fonts');
    addTearDown(() => dir.delete(recursive: true));
    final registered = <(String, String, bool, bool)>[];

    Future<void> register({
      required String family,
      required String path,
      required bool bold,
      required bool italic,
    }) async => registered.add((family, path, bold, italic));

    await installReaderFonts(
      register: register,
      cacheDir: dir.path,
      bundle: rootBundle,
    );
    // A second run (next app start) reuses the files.
    await installReaderFonts(
      register: register,
      cacheDir: dir.path,
      bundle: rootBundle,
    );

    expect(registered, hasLength(readerFontFiles.length * 2));
    for (final (i, face) in readerFontFiles.indexed) {
      final (family, path, bold, italic) = registered[i];
      expect((family, bold, italic), (face.family, face.bold, face.italic));
      final asset = await rootBundle.load(face.asset);
      expect(File(path).lengthSync(), asset.lengthInBytes, reason: face.asset);
    }
  });
}
