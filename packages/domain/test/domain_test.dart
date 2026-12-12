import 'dart:io';
import 'dart:isolate';

import 'package:test/test.dart';

/// Imports or exports that would make `domain` impure (Flutter, IO or FFI).
final _forbidden = RegExp(
  r'''^\s*(import|export)\s+['"](dart:io|dart:ffi|dart:ui|package:flutter|package:ffi/)''',
  multiLine: true,
);

/// Pubspec entries that would pull Flutter or FFI into `domain`.
final _forbiddenDependency = RegExp(
  r'^\s+(flutter|flutter_test|ffi|sdk:\s*flutter)\b',
  multiLine: true,
);

void main() {
  test('domain library code has no Flutter, dart:io or FFI imports', () async {
    final entry = await Isolate.resolvePackageUri(
      Uri.parse('package:domain/domain.dart'),
    );
    final libDir = File.fromUri(entry!).parent;
    final sources = libDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList();
    expect(sources, isNotEmpty);

    final offenders = <String>[
      for (final f in sources)
        for (final m in _forbidden.allMatches(f.readAsStringSync()))
          '${f.path}: ${m.group(0)!.trim()}',
    ];
    expect(offenders, isEmpty);

    final pubspec = File.fromUri(libDir.parent.uri.resolve('pubspec.yaml'));
    expect(
      _forbiddenDependency
          .allMatches(pubspec.readAsStringSync())
          .map((m) => m.group(0)!.trim()),
      isEmpty,
    );
  });
}
