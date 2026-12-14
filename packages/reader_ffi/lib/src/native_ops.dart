// Blocking libreader calls. Every function here runs on the helper isolate (see helper_isolate.dart): it
// takes and returns only sendable values, reads lr_last_error() on the failing thread with no await in
// between, and frees whatever libreader allocated before returning.
import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:domain/domain.dart';
import 'package:ffi/ffi.dart';

import 'bindings.g.dart';
import 'errors.dart';
import 'helper_isolate.dart';

void _check(LibReaderBindings b, lr_status status) {
  if (status == lr_status.LR_OK) return;
  throw ReaderException(
    readerErrorOf(status),
    nativeString(b.lr_last_error()) ?? '',
  );
}

ReaderError readerErrorOf(lr_status s) => switch (s) {
  lr_status.LR_E_ARG => ReaderError.argument,
  lr_status.LR_E_OPEN => ReaderError.open,
  lr_status.LR_E_PASSWORD => ReaderError.password,
  lr_status.LR_E_RANGE => ReaderError.range,
  lr_status.LR_E_RENDER => ReaderError.render,
  lr_status.LR_E_CANCELLED => ReaderError.cancelled,
  lr_status.LR_E_OOM => ReaderError.outOfMemory,
  lr_status.LR_OK || lr_status.LR_E_INTERNAL => ReaderError.internal,
};

BookFormat _formatOf(lr_format f) => switch (f) {
  lr_format.LR_FMT_PDF => BookFormat.pdf,
  lr_format.LR_FMT_EPUB => BookFormat.epub,
  lr_format.LR_FMT_MOBI => BookFormat.mobi,
  lr_format.LR_FMT_FB2 => BookFormat.fb2,
  lr_format.LR_FMT_XPS => BookFormat.xps,
  lr_format.LR_FMT_CBZ => BookFormat.cbz,
  lr_format.LR_FMT_IMAGE => BookFormat.image,
  lr_format.LR_FMT_TXT => BookFormat.txt,
  lr_format.LR_FMT_UNKNOWN => BookFormat.unknown,
};

Pointer<lr_doc> _doc(int address) => Pointer<lr_doc>.fromAddress(address);

/// Decodes a NUL-terminated UTF-8 string, tolerating bad bytes: lr_last_error() is truncated at a byte
/// limit (possibly mid-character) and metadata comes from arbitrary files.
String? nativeString(Pointer<Char> p) {
  if (p == nullptr) return null;
  final bytes = p.cast<Uint8>();
  final length = p.cast<Utf8>().length;
  return utf8.decode(bytes.asTypedList(length), allowMalformed: true);
}

/// `lr_init` with the address returned by `NativeApi.initializeApiDLData`.
void nativeInit(int apiDlData, int workerThreads, int storeLimitBytes) {
  final b = helperBindings;
  _check(
    b,
    b.lr_init(
      Pointer<Void>.fromAddress(apiDlData),
      workerThreads,
      storeLimitBytes,
    ),
  );
}

void nativeShutdown() => helperBindings.lr_shutdown();

/// `lr_register_font`: reads the font file now.
void nativeRegisterFont(String family, String path, bool bold, bool italic) {
  final b = helperBindings;
  using((arena) {
    _check(
      b,
      b.lr_register_font(
        family.toNativeUtf8(allocator: arena).cast(),
        path.toNativeUtf8(allocator: arena).cast(),
        bold ? 1 : 0,
        italic ? 1 : 0,
      ),
    );
  });
}

/// Opens [path]; returns the `lr_doc*` address and its info. Nothing leaks if reading the info fails.
(int, DocInfo) nativeOpen(String path) {
  final b = helperBindings;
  return using((arena) {
    final out = arena<Pointer<lr_doc>>();
    _check(b, b.lr_doc_open(path.toNativeUtf8(allocator: arena).cast(), out));
    final doc = out.value;
    try {
      return (doc.address, _info(b, doc));
    } catch (_) {
      b.lr_doc_close(doc);
      rethrow;
    }
  });
}

DocInfo _info(LibReaderBindings b, Pointer<lr_doc> doc) {
  return using((arena) {
    final info = arena<lr_doc_info>();
    _check(b, b.lr_doc_info_get(doc, info));
    try {
      final i = info.ref;
      return DocInfo(
        format: _formatOf(i.format),
        reflowable: i.reflowable != 0,
        chapterCount: i.chapter_count,
        pageCount: i.page_count,
        hasTextLayer: i.has_text_layer != 0,
        title: nativeString(i.title),
        author: nativeString(i.author),
      );
    } finally {
      b.lr_free_doc_info(info);
    }
  });
}

void nativeClose(int doc) => helperBindings.lr_doc_close(_doc(doc));

/// Lays the document out; returns the page count and the info for the new layout.
(int, DocInfo) nativeLayout(
  int doc,
  double width,
  double height,
  double fontSize,
  String? userCss,
) {
  final b = helperBindings;
  return using((arena) {
    final params = arena<lr_layout_params>();
    params.ref
      ..page_width_pt = width
      ..page_height_pt = height
      ..font_size_pt = fontSize
      ..user_css = userCss == null
          ? nullptr
          : userCss.toNativeUtf8(allocator: arena).cast();
    final count = arena<Int32>();
    _check(b, b.lr_layout(_doc(doc), params, count));
    return (count.value, _info(b, _doc(doc)));
  });
}

(int, int) nativePageToLocation(int doc, int page) {
  final b = helperBindings;
  return using((arena) {
    final out = arena<lr_location>();
    _check(b, b.lr_page_to_location(_doc(doc), page, out));
    return (out.ref.chapter, out.ref.page_in_chapter);
  });
}

int nativeLocationToPage(int doc, int chapter, int pageInChapter) {
  final b = helperBindings;
  return using((arena) {
    final loc = arena<lr_location>();
    loc.ref
      ..chapter = chapter
      ..page_in_chapter = pageInChapter;
    final out = arena<Int32>();
    _check(b, b.lr_location_to_page(_doc(doc), loc.ref, out));
    return out.value;
  });
}

/// Renders page 0 to fit [maxW] × [maxH]; returns its size and a Dart copy of the pixels (the native
/// buffer is freed here). Null when libreader cannot make a cover: no page, or page 0 fails to render.
(int, int, Uint8List)? nativeCover(int doc, int maxW, int maxH) {
  final b = helperBindings;
  return using((arena) {
    final w = arena<Int32>();
    final h = arena<Int32>();
    final stride = arena<Int32>();
    final pixels = arena<Int64>();
    final status = b.lr_render_cover(
      _doc(doc),
      maxW,
      maxH,
      w,
      h,
      stride,
      pixels,
    );
    if (status == lr_status.LR_E_RANGE || status == lr_status.LR_E_RENDER) {
      return null;
    }
    _check(b, status);
    try {
      final out = Uint8List(w.value * h.value * 4);
      for (var row = 0; row < h.value; row++) {
        out.setRange(
          row * w.value * 4,
          (row + 1) * w.value * 4,
          Pointer<Uint8>.fromAddress(pixels.value + row * stride.value)
              .asTypedList(w.value * 4),
        );
      }
      return (w.value, h.value, out);
    } finally {
      b.lr_free_pixels(pixels.value);
    }
  });
}

/// The glyphs (characters and the separators between them) and image blocks of [page]. The native
/// arrays are freed here.
PageText nativePageText(int doc, int page) {
  final b = helperBindings;
  return using((arena) {
    final out = arena<lr_page_text>();
    _check(b, b.lr_page_text_get(_doc(doc), page, out));
    try {
      final t = out.ref;
      final glyphs = List<Glyph>.generate(t.count, (i) {
        final g = t.glyphs[i];
        return Glyph(
          codeUnit: g.ch,
          chapter: g.chapter,
          offset: g.offset,
          box: Rect(left: g.x0, top: g.y0, right: g.x1, bottom: g.y1),
        );
      }, growable: false);
      final r = t.image_blocks;
      final blocks = List<Rect>.generate(
        t.image_block_count,
        (i) => Rect(
          left: r[4 * i],
          top: r[4 * i + 1],
          right: r[4 * i + 2],
          bottom: r[4 * i + 3],
        ),
        growable: false,
      );
      return PageText(glyphs: glyphs, imageBlocks: blocks);
    } finally {
      b.lr_free_page_text(out);
    }
  });
}

int nativeChapterLength(int doc, int chapter) {
  final b = helperBindings;
  return using((arena) {
    final out = arena<Int32>();
    _check(b, b.lr_chapter_length(_doc(doc), chapter, out));
    return out.value;
  });
}

/// UTF-16 units `[start, end)` of [chapter]'s text. The native string is freed here.
String nativeChapterTextRange(int doc, int chapter, int start, int end) {
  final b = helperBindings;
  return using((arena) {
    final out = arena<Pointer<Char>>();
    _check(b, b.lr_chapter_text_range(_doc(doc), chapter, start, end, out));
    try {
      return nativeString(out.value) ?? '';
    } finally {
      b.lr_free_string(out.value);
    }
  });
}

/// Matches of [query] (see `BookDocument.search`). The native array is freed here.
List<SearchHit> nativeSearch(int doc, String query, int maxHits) {
  final b = helperBindings;
  return using((arena) {
    final out = arena<lr_hits>();
    _check(
      b,
      b.lr_search(
        _doc(doc),
        query.toNativeUtf8(allocator: arena).cast(),
        maxHits,
        out,
      ),
    );
    try {
      final h = out.ref;
      return List<SearchHit>.generate(h.count, (i) {
        final hit = h.hits[i];
        return SearchHit(chapter: hit.chapter, start: hit.start, end: hit.end);
      }, growable: false);
    } finally {
      b.lr_free_hits(out);
    }
  });
}

/// One outline entry as libreader returns it: its target is a chapter-text position.
typedef RawOutlineEntry = ({int level, String title, int chapter, int offset});

/// The outline (see `lr_outline_get`). The native items and titles are freed here.
List<RawOutlineEntry> nativeOutline(int doc) {
  final b = helperBindings;
  return using((arena) {
    final out = arena<lr_outline>();
    _check(b, b.lr_outline_get(_doc(doc), out));
    try {
      final o = out.ref;
      return List<RawOutlineEntry>.generate(o.count, (i) {
        final item = o.items[i];
        return (
          level: item.level,
          title: nativeString(item.title) ?? '',
          chapter: item.chapter,
          offset: item.offset,
        );
      }, growable: false);
    } finally {
      b.lr_free_outline(out);
    }
  });
}

(double, double) nativePageSize(int doc, int page) {
  final b = helperBindings;
  return using((arena) {
    final w = arena<Float>();
    final h = arena<Float>();
    _check(b, b.lr_page_size(_doc(doc), page, w, h));
    return (w.value, h.value);
  });
}
