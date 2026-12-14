import 'package:domain/domain.dart';
import 'package:reader_ffi/reader_ffi.dart';

/// Page text of one layout, fetched once per page and shared by search hits, highlights and selection.
/// Least recently used pages are dropped past [capacity]; a failed fetch is not kept.
final class PageTextCache {
  PageTextCache(this._doc, {this.capacity = 48});

  final BookDocument _doc;
  final int capacity;
  final _pages = <int, Future<PageText>>{};

  Future<PageText> get(int page) {
    final hit = _pages.remove(page);
    if (hit != null) return _pages[page] = hit;
    final fetched = _doc.pageText(page);
    _pages[page] = fetched;
    fetched.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_pages[page], fetched)) _pages.remove(page);
      },
    );
    while (_pages.length > capacity) {
      _pages.remove(_pages.keys.first);
    }
    return fetched;
  }
}
