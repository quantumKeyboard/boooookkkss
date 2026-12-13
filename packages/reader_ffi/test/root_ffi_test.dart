import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reader_ffi/src/helper_isolate.dart';
import 'package:reader_ffi/src/root_ffi.dart';

void main() {
  test('the budget is 1 ms', () {
    expect(rootFfiBudget, const Duration(milliseconds: 1));
  });

  test('a call on the calling isolate over budget fails (debug assertion)', () {
    expect(
      () => debugTimedRootCall(
        'slow call',
        () => sleep(const Duration(milliseconds: 5)),
      ),
      throwsA(
        isA<AssertionError>().having(
          (e) => e.message,
          'message',
          contains('slow call'),
        ),
      ),
    );
  });

  test('a call within budget returns its result', () {
    expect(debugTimedRootCall('fast call', () => 42), 42);
  });

  test('blocking bindings refuse to run outside the helper isolate', () {
    expect(isHelperIsolate, isFalse);
    expect(() => helperBindings, throwsStateError);
  });
}
