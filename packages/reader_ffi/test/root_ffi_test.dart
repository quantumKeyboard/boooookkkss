import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reader_ffi/src/helper_isolate.dart';
import 'package:reader_ffi/src/root_ffi.dart';

void main() {
  test('the budget is 1 ms', () {
    expect(rootFfiBudget, const Duration(milliseconds: 1));
  });

  test('a call over budget still returns its result, then reports an assertion to the zone', () {
    // The native call has already happened: throwing through the caller would leave its bookkeeping
    // half-done, so the violation goes to the zone (a test failure, or the app's error handler).
    final errors = <Object>[];
    final result = runZonedGuarded(
      () => debugTimedRootCall('slow call', () {
        sleep(const Duration(milliseconds: 5));
        return 7;
      }),
      (e, _) => errors.add(e),
    );
    expect(result, 7);
    expect(errors, [
      isA<AssertionError>().having(
        (e) => e.message,
        'message',
        contains('slow call'),
      ),
    ]);
  });

  test('a call within budget returns its result', () {
    expect(debugTimedRootCall('fast call', () => 42), 42);
  });

  test('blocking bindings refuse to run outside the helper isolate', () {
    expect(isHelperIsolate, isFalse);
    expect(() => helperBindings, throwsStateError);
  });
}
