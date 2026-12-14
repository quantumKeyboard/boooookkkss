import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// F-DS-03: every component listed in docs/modules/design_system.md has a golden image.
void main() {
  test('each component in the module spec has a golden file', () {
    final spec = File('../../docs/modules/design_system.md').readAsStringSync();
    final line = RegExp(
      r'^- Components:.*?(?=\n- Icons)',
      dotAll: true,
      multiLine: true,
    ).firstMatch(spec)!.group(0)!;
    final names = RegExp(r'`([A-Z]\w+)')
        .allMatches(line)
        .map((m) => m.group(1)!)
        .toList();
    expect(names.length, greaterThanOrEqualTo(11), reason: line);
    for (final name in names) {
      final snake = name
          .replaceAllMapped(RegExp(r'(?<=[a-z])[A-Z]'), (m) => '_${m.group(0)}')
          .toLowerCase();
      expect(
        File('test/goldens/$snake.png').existsSync(),
        isTrue,
        reason: '$name has no test/goldens/$snake.png',
      );
    }
  });
}
