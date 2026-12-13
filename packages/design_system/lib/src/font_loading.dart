/// Loads the bundled fonts for tests (goldens show real type, not Ahem blocks).
library;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'tokens.dart';
import 'typography.dart';

const _files = <String, List<String>>{
  BkFonts.oswald: ['Oswald.ttf'],
  BkFonts.cormorantGaramond: ['CormorantGaramond.ttf'],
  BkFonts.manrope: ['Manrope.ttf'],
  BkFonts.andadaPro: ['AndadaPro.ttf', 'AndadaPro-Italic.ttf'],
  BkFonts.lora: ['Lora.ttf', 'Lora-Italic.ttf'],
  BkFonts.literata: ['Literata.ttf', 'Literata-Italic.ttf'],
  BkFonts.raleway: ['Raleway.ttf', 'Raleway-Italic.ttf'],
  BkFonts.openDyslexic: [
    'OpenDyslexic-Regular.otf',
    'OpenDyslexic-Bold.otf',
    'OpenDyslexic-Italic.otf',
    'OpenDyslexic-Bold-Italic.otf',
  ],
};

/// Registers every bundled family under `packages/design_system/<Family>`, the name a
/// `TextStyle(package: 'design_system')` resolves to. Works from this package's own tests and from
/// a dependent package's tests. Call in `setUpAll`.
Future<void> loadDesignSystemFonts() async {
  for (final entry in _files.entries) {
    final loader = FontLoader('packages/${BkFonts.package}/${entry.key}');
    for (final file in entry.value) {
      loader.addFont(_load('assets/fonts/$file'));
    }
    await loader.load();
  }
}

Future<ByteData> _load(String path) async {
  try {
    return await rootBundle.load('packages/${BkFonts.package}/$path');
  } on FlutterError {
    return rootBundle.load(
      path,
    ); // running inside the design_system package itself
  }
}

/// The canvas goldens are drawn on: `ink`, [padding] all round, wrapping its child (or a fixed [size]).
/// Pump it with [goldenApp] and match `find.byType(GoldenSurface)`.
class GoldenSurface extends StatelessWidget {
  const GoldenSurface({
    super.key,
    required this.child,
    this.padding = BkSpacing.s24,
    this.size,
  });

  final Widget child;
  final double padding;

  /// Fixed size, or null to wrap the child.
  final Size? size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        color: BkColors.ink,
        width: size?.width,
        height: size?.height,
        padding: EdgeInsets.all(padding),
        child: child,
      ),
    );
  }
}

/// Root for a golden test: top-left aligned (so [GoldenSurface] keeps its own size instead of
/// filling the test view), LTR,.
Widget goldenApp(Widget surface) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(alignment: Alignment.topLeft, child: surface),
);
