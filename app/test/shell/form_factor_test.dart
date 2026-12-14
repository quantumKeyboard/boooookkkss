import 'package:boooookkkss/shell/form_factor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Windows is always desktop, even in a narrow window', () {
    for (final w in [320.0, 600.0, 839.0, 840.0, 1440.0]) {
      expect(formFactorFor(TargetPlatform.windows, w), FormFactor.desktop);
    }
  });

  test('Android is a phone below 840 dp and desktop from 840 dp', () {
    expect(formFactorFor(TargetPlatform.android, 412), FormFactor.phone);
    expect(formFactorFor(TargetPlatform.android, 839.9), FormFactor.phone);
    expect(formFactorFor(TargetPlatform.android, 840), FormFactor.desktop);
    expect(formFactorFor(TargetPlatform.android, 1280), FormFactor.desktop);
  });
}
