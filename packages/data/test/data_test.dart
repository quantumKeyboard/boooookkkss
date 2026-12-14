import 'package:data/data.dart';
import 'package:test/test.dart';

void main() {
  test('settings keys for reader prefs', () {
    expect(SettingsKeys.readerDefaults, 'reader.defaults');
    expect(SettingsKeys.readerBook('b1'), 'reader.book.b1');
  });

  test('the no-op sink accepts writes', () async {
    await const NoOpSink().append('progress', 'b1', const {});
  });
}
