import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:reader_ffi/src/helper_isolate.dart';

String _isolateName() => Isolate.current.debugName ?? '';
bool _onHelper() => isHelperIsolate;
int _boom() => throw const FormatException('boom');

/// Built outside any closure that sees `helper`, so the task captures only [v].
T Function() _value<T>(T v) =>
    () => v;

void main() {
  late HelperIsolate helper;
  setUp(() async => helper = await HelperIsolate.spawn(null));
  tearDown(() => helper.stop());

  test('tasks run on the helper isolate, not the caller', () async {
    expect(await helper.run(_onHelper), isTrue);
    expect(await helper.run(_isolateName), 'reader_ffi helper');
    expect(isHelperIsolate, isFalse);
  });

  test('tasks run in submission order', () async {
    final results = await Future.wait([
      for (var i = 0; i < 50; i++) helper.run(_value(i)),
    ]);
    expect(results, List.generate(50, (i) => i));
  });

  test('errors thrown by a task reach the caller with their type', () async {
    await expectLater(helper.run(_boom), throwsA(isA<FormatException>()));
    expect(await helper.run(_value(1)), 1, reason: 'helper survives errors');
  });

  test('a task that captures an unsendable value fails, not hangs', () async {
    final port = RawReceivePort();
    addTearDown(port.close);
    await expectLater(helper.run(() => port.hashCode), throwsArgumentError);
  });

  test('stop drains queued tasks, then refuses new ones', () async {
    final queued = helper.run(_value('done'));
    final stopped = helper.stop();
    expect(await queued, 'done');
    await stopped;
    await expectLater(helper.run(_value(0)), throwsStateError);
  });
}
