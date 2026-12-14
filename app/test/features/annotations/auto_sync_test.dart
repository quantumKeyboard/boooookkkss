import 'dart:async';

import 'package:boooookkkss/features/annotations/auto_sync.dart';
import 'package:flutter_test/flutter_test.dart';

/// The service's own debounce is 1 s (5 s budget, DESIGN §14); the tests run it at a tenth of that in real time.
const debounce = Duration(milliseconds: 100);
Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  test('the default debounce is 1 s', () {
    final s = AnnotationAutoSync(
      changes: const Stream.empty(),
      write: (_) async {},
    );
    expect(s.debounce, const Duration(seconds: 1));
    unawaited(s.dispose());
  });

  late StreamController<String> changes;
  late List<String> writes;
  late List<String> errors;
  late AnnotationAutoSync sync;

  void start({Future<void> Function(String)? write}) {
    changes = StreamController<String>();
    writes = [];
    errors = [];
    sync = AnnotationAutoSync(
      changes: changes.stream,
      write: write ?? (id) async => writes.add(id),
      onError: (id, e) => errors.add('$id: $e'),
      debounce: debounce,
    );
  }

  test('a change is written after the debounce', () async {
    start();
    changes.add('a');
    await wait(40);
    expect(writes, isEmpty);
    await wait(200);
    expect(writes, ['a']);
    await sync.dispose();
  });

  test('quick edits to one book → one write; books are independent', () async {
    start();
    for (var i = 0; i < 5; i++) {
      changes.add('a');
      await wait(30);
    }
    changes.add('b');
    expect(writes, isEmpty);
    await wait(250);
    expect(writes, ['a', 'b']);
    changes.add('a'); // a delete is a change like any other
    await wait(200);
    expect(writes, ['a', 'b', 'a']);
    await sync.dispose();
  });

  test('a failure is reported and the service keeps going', () async {
    var fail = true;
    start(
      write: (id) async {
        if (fail) throw StateError('disk full');
        writes.add(id);
      },
    );
    changes.add('a');
    await wait(250);
    expect(errors, ['a: Bad state: disk full']);
    fail = false;
    changes.add('a');
    await wait(250);
    expect(writes, ['a']);
    await sync.dispose();
  });

  test('dispose drops pending changes', () async {
    start();
    changes.add('a');
    await wait(50);
    await sync.dispose();
    await wait(200);
    expect(writes, isEmpty);
  });
}
