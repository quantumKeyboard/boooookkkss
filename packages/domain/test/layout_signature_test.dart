import 'dart:math';

import 'package:domain/domain.dart';
import 'package:test/test.dart';

typedef _Params = ({
  String fontFamily,
  double fontSize,
  double width,
  double lineSpacing,
  double margins,
  String themeCss,
});

String _sig(_Params p) => layoutSignature(
  fontFamily: p.fontFamily,
  fontSize: p.fontSize,
  width: p.width,
  lineSpacing: p.lineSpacing,
  margins: p.margins,
  themeCss: p.themeCss,
);

_Params _random(Random r) => (
  fontFamily: ['Literata', 'Inter', 'Georgia', ''][r.nextInt(4)],
  fontSize: 8 + r.nextInt(40) / 2,
  width: 200 + r.nextDouble() * 1800,
  lineSpacing: 1 + r.nextInt(10) / 10,
  margins: r.nextInt(64).toDouble(),
  themeCss: ['', 'body{color:#000}', 'p{margin:0}'][r.nextInt(3)],
);

void main() {
  group('layoutSignature', () {
    test(
      'golden: encoding is frozen (computed independently with sha256sum '
      'over "ls1" + length-prefixed UTF-8 strings + big-endian float64s)',
      () {
        expect(
          layoutSignature(
            fontFamily: 'A',
            fontSize: 1,
            width: 2,
            lineSpacing: 0.5,
            margins: 0,
            themeCss: '',
          ),
          'b6542731c4f55980898816a9d36d79ca9d933389f4c57be77d087dd9e5663792',
        );
      },
    );

    test('golden: UTF-8 byte lengths, every field in order (sha256sum)', () {
      // 'Ü' is 2 UTF-8 bytes but 1 UTF-16 unit; numbers are all distinct.
      expect(
        layoutSignature(
          fontFamily: 'Ü',
          fontSize: 12,
          width: 400,
          lineSpacing: 1.5,
          margins: 16,
          themeCss: 'p{}',
        ),
        '41c3f14f9e616823debedda7b1ec4ccc7c39b251cb1a796804abf610d78583e7',
      );
    });

    test('property: stable for equal inputs, different when any one field '
        'changes', () {
      final r = Random(7);
      for (var i = 0; i < 300; i++) {
        final p = _random(r);
        final s = _sig(p);
        expect(s, matches(RegExp(r'^[0-9a-f]{64}$')));
        expect(
          _sig((
            fontFamily: p.fontFamily,
            fontSize: p.fontSize,
            width: p.width,
            lineSpacing: p.lineSpacing,
            margins: p.margins,
            themeCss: p.themeCss,
          )),
          s,
        );
        final variants = <_Params>[
          (
            fontFamily: '${p.fontFamily}x',
            fontSize: p.fontSize,
            width: p.width,
            lineSpacing: p.lineSpacing,
            margins: p.margins,
            themeCss: p.themeCss,
          ),
          (
            fontFamily: p.fontFamily,
            fontSize: p.fontSize + 0.5,
            width: p.width,
            lineSpacing: p.lineSpacing,
            margins: p.margins,
            themeCss: p.themeCss,
          ),
          (
            fontFamily: p.fontFamily,
            fontSize: p.fontSize,
            width: p.width + 1,
            lineSpacing: p.lineSpacing,
            margins: p.margins,
            themeCss: p.themeCss,
          ),
          (
            fontFamily: p.fontFamily,
            fontSize: p.fontSize,
            width: p.width,
            lineSpacing: p.lineSpacing + 0.1,
            margins: p.margins,
            themeCss: p.themeCss,
          ),
          (
            fontFamily: p.fontFamily,
            fontSize: p.fontSize,
            width: p.width,
            lineSpacing: p.lineSpacing,
            margins: p.margins + 1,
            themeCss: p.themeCss,
          ),
          (
            fontFamily: p.fontFamily,
            fontSize: p.fontSize,
            width: p.width,
            lineSpacing: p.lineSpacing,
            margins: p.margins,
            themeCss: '${p.themeCss} ',
          ),
        ];
        for (final v in variants) {
          expect(_sig(v), isNot(s), reason: 'changed field in $v vs $p');
        }
      }
    });

    test(
      'text moved between fontFamily and themeCss changes the signature',
      () {
        String sig(String family, String css) => layoutSignature(
          fontFamily: family,
          fontSize: 12,
          width: 400,
          lineSpacing: 1.2,
          margins: 16,
          themeCss: css,
        );
        expect(sig('ab', ''), isNot(sig('a', 'b')));
        expect(sig('', 'ab'), isNot(sig('ab', '')));
      },
    );

    test('negative zero and zero give the same signature', () {
      String sig(double margins) => layoutSignature(
        fontFamily: 'Inter',
        fontSize: 12,
        width: 400,
        lineSpacing: 1.2,
        margins: margins,
        themeCss: '',
      );
      expect(sig(-0.0), sig(0.0));
    });

    test('rejects non-finite numbers', () {
      expect(
        () => layoutSignature(
          fontFamily: 'Inter',
          fontSize: double.nan,
          width: 400,
          lineSpacing: 1.2,
          margins: 0,
          themeCss: '',
        ),
        throwsArgumentError,
      );
      expect(
        () => layoutSignature(
          fontFamily: 'Inter',
          fontSize: 12,
          width: double.infinity,
          lineSpacing: 1.2,
          margins: 0,
          themeCss: '',
        ),
        throwsArgumentError,
      );
    });
  });
}
