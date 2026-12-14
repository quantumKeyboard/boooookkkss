/*
 * lr_bench — measurements for ADR 0009 (tall-page continuous layout vs paged + page-offset table).
 * Not a test: never registered with CTest. Build it in Release (Debug MuPDF is several times slower):
 *
 *   cmake -S native/libreader -B native/libreader/build -DLR_BUILD_TESTS=ON
 *   cmake --build native/libreader/build --config Release --target lr_bench
 *   native/libreader/build/tests/Release/lr_bench.exe run <book> <page_w_pt> <page_h_pt> <font_pt>
 *   native/libreader/build/tests/Release/lr_bench.exe maketxt <book> <out.txt>
 *   native/libreader/build/tests/Release/lr_bench.exe makeepub <book> <out.epub>
 *   native/libreader/build/tests/Release/lr_bench.exe textcache <book>
 *
 * `run` prints one key=value line per measurement. Run one process per configuration so that the process
 * memory numbers belong to that configuration only. `makeepub` writes the book's chapter texts as ONE spine item,
 * a <p> per paragraph (a book without a chapter split). `maketxt` writes them to a .txt file, which MuPDF turns
 * into a single <pre> block (one giant text run).
 */
#include "libreader.h"
#include "lr_test_api.h"
#include "lr_test_threads.h"

#include "dart_native_api.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#  define WIN32_LEAN_AND_MEAN
#  include <windows.h>
#  include <psapi.h>
#else
#  include <time.h>
#endif

/* ---------- clock and memory ---------- */
static double now_ms(void) {
#ifdef _WIN32
  static LARGE_INTEGER freq;
  LARGE_INTEGER t;
  if (!freq.QuadPart) QueryPerformanceFrequency(&freq);
  QueryPerformanceCounter(&t);
  return (double)t.QuadPart * 1000.0 / (double)freq.QuadPart;
#else
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec * 1000.0 + ts.tv_nsec / 1e6;
#endif
}

/* Private bytes and peak working set of this process, in MB (-1 where unsupported). */
static void mem_mb(double* priv, double* peak) {
  *priv = *peak = -1;
#ifdef _WIN32
  PROCESS_MEMORY_COUNTERS_EX pmc;
  if (GetProcessMemoryInfo(GetCurrentProcess(), (PROCESS_MEMORY_COUNTERS*)&pmc, sizeof pmc)) {
    *priv = pmc.PrivateUsage / 1048576.0;
    *peak = pmc.PeakWorkingSetSize / 1048576.0;
  }
#endif
}

static void print_mem(const char* when) {
  double priv, peak;
  mem_mb(&priv, &peak);
  printf("mem.%s.private_mb=%.1f\nmem.%s.peak_ws_mb=%.1f\n", when, priv, when, peak);
}

static void die(const char* what) {
  fprintf(stderr, "lr_bench: %s failed: %s\n", what, lr_last_error());
  exit(2);
}

static int cmp_double(const void* a, const void* b) {
  double x = *(const double*)a, y = *(const double*)b;
  return x < y ? -1 : x > y;
}

/* ---------- synchronous tile rendering through the post hook ---------- */
static int64_t g_done_id = -1, g_done_status, g_done_addr;

static bool capture_post(int64_t port, Dart_CObject* msg) {
  (void)port;
  lr_test_lock();
  if (msg && msg->type == Dart_CObject_kArray && msg->value.as_array.length == 6) {
    g_done_id = msg->value.as_array.values[0]->value.as_int64;
    g_done_status = msg->value.as_array.values[1]->value.as_int64;
    g_done_addr = msg->value.as_array.values[5]->value.as_int64;
  }
  lr_test_notify_all();
  lr_test_unlock();
  return true;
}

/* Renders one tile and returns the wall time from request to posted result, in ms. */
static double render_ms(lr_doc* doc, int32_t page, float scale, int32_t y, int32_t w, int32_t h) {
  static int64_t next_id = 1;
  int64_t id = next_id++;
  lr_tile_request r;
  memset(&r, 0, sizeof r);
  r.page = page;
  r.scale = scale;
  r.y = y;
  r.w = w;
  r.h = h;
  r.background_rgba = 0xffffffffu;
  double t0 = now_ms();
  if (lr_render_tile_async(doc, &r, id, 1) != LR_OK) die("lr_render_tile_async");
  lr_test_lock();
  while (g_done_id != id && now_ms() - t0 < 120000.0) lr_test_wait(50);
  int done = g_done_id == id;
  int64_t status = g_done_status, addr = g_done_addr;
  lr_test_unlock();
  if (!done) {
    fprintf(stderr, "lr_bench: no result for tile page %d y %d within 120 s\n", (int)page, (int)y);
    exit(2);
  }
  double t = now_ms() - t0;
  if (status != LR_OK) {
    fprintf(stderr, "lr_bench: tile page %d y %d -> status %lld\n", (int)page, (int)y, (long long)status);
    exit(2);
  }
  lr_free_pixels(addr);
  return t;
}

/* Median of n warm renders of the same tile. */
static double warm_render_ms(lr_doc* doc, int32_t page, float scale, int32_t y, int32_t w, int32_t h) {
  double t[7];
  for (int i = 0; i < 7; i++) t[i] = render_ms(doc, page, scale, y, w, h);
  qsort(t, 7, sizeof t[0], cmp_double);
  return t[3];
}

/* ---------- helpers ---------- */
static lr_doc* open_laid_out(const char* path, const lr_layout_params* lp, double* open_ms, double* layout_ms,
                             int32_t* pages) {
  lr_doc* doc = NULL;
  double t0 = now_ms();
  if (lr_doc_open(path, &doc) != LR_OK) die("lr_doc_open");
  double t1 = now_ms();
  if (lr_layout(doc, lp, pages) != LR_OK) die("lr_layout");
  double t2 = now_ms();
  if (open_ms) *open_ms = t1 - t0;
  if (layout_ms) *layout_ms = t2 - t1;
  return doc;
}

static int32_t first_page_of(lr_doc* doc, int32_t chapter) {
  lr_location loc = {chapter, 0};
  int32_t page = -1;
  if (lr_location_to_page(doc, loc, &page) != LR_OK) die("lr_location_to_page");
  return page;
}

/* Lowest glyph / image bottom on a page (content height in page points; 0 for an empty page). */
static float content_bottom(const lr_page_text* t) {
  float b = 0;
  for (int i = 0; i < t->count; i++)
    if (t->glyphs[i].y1 > b) b = t->glyphs[i].y1;
  for (int i = 0; i < t->image_block_count; i++)
    if (t->image_blocks[4 * i + 3] > b) b = t->image_blocks[4 * i + 3];
  return b;
}

/* Where a chapter spans 2..16 pages, how far down each page its content reaches (forced page break vs
 * overflow of the page height). At most 4 chapters. */
static void print_multi_page_chapters(lr_doc* doc, int32_t chapters, int32_t pages) {
  for (int32_t c = 0, shown = 0; c < chapters && shown < 4; c++) {
    int32_t first = first_page_of(doc, c);
    int32_t next = c + 1 < chapters ? first_page_of(doc, c + 1) : pages;
    if (next - first < 2 || next - first > 16) continue;
    shown++;
    printf("chapter_%d_page_content_bottoms_pt=", (int)c);
    for (int32_t p = first; p < next; p++) {
      lr_page_text t;
      if (lr_page_text_get(doc, p, &t) != LR_OK) die("lr_page_text_get");
      printf("%s%.0f", p == first ? "" : ",", content_bottom(&t));
      lr_free_page_text(&t);
    }
    printf("\n");
  }
}

/* ---------- run ---------- */
static int run(const char* path, float w, float h, float font) {
  lr_test_set_post_hook(capture_post);
  if (lr_init(NULL, 2, 0) != LR_OK) die("lr_init");
  print_mem("start");

  lr_layout_params lp = {w, h, font, NULL};
  double open_ms, layout_ms;
  int32_t pages = 0;
  lr_doc* doc = open_laid_out(path, &lp, &open_ms, &layout_ms, &pages);
  lr_doc_info info;
  if (lr_doc_info_get(doc, &info) != LR_OK) die("lr_doc_info_get");
  int32_t chapters = info.chapter_count;
  lr_free_doc_info(&info);
  printf("book=%s\npage_w=%g\npage_h=%g\nfont=%g\n", path, w, h, font);
  printf("open_ms=%.1f\nlayout_ms=%.1f\nchapters=%d\npages=%d\n", open_ms, layout_ms, (int)chapters, (int)pages);
  print_mem("after_layout");

  /* Pages per chapter: in tall mode every chapter should be exactly one page. */
  int32_t max_ppc = 0, multi = 0;
  for (int32_t c = 0; c < chapters; c++) {
    int32_t first = first_page_of(doc, c);
    int32_t next = c + 1 < chapters ? first_page_of(doc, c + 1) : pages;
    int32_t n = next - first;
    if (n > max_ppc) max_ppc = n;
    if (n > 1) multi++;
  }
  printf("max_pages_per_chapter=%d\nchapters_over_one_page=%d\n", (int)max_ppc, (int)multi);
  float pw, ph;
  if (lr_page_size(doc, 0, &pw, &ph) != LR_OK) die("lr_page_size");
  printf("page_size_pt=%.1fx%.1f\n", pw, ph);

  /* Longest chapter by text length (this extracts every chapter once through the reference layout). */
  double t0 = now_ms();
  int32_t longest = 0, longest_len = -1;
  int64_t total_len = 0;
  for (int32_t c = 0; c < chapters; c++) {
    int32_t len = 0;
    if (lr_chapter_length(doc, c, &len) != LR_OK) die("lr_chapter_length");
    total_len += len;
    if (len > longest_len) longest_len = len, longest = c;
  }
  printf("chapter_lengths_ms=%.1f\nbook_utf16_units=%lld\nlongest_chapter=%d\nlongest_chapter_utf16_units=%d\n",
         now_ms() - t0, (long long)total_len, (int)longest, (int)longest_len);
  print_mem("after_chapter_lengths");

  /* The table of contents (once, then again: what a second open of the TOC costs). */
  for (int i = 0; i < 2; i++) {
    double o0 = now_ms();
    lr_outline o;
    if (lr_outline_get(doc, &o) != LR_OK) die("lr_outline_get");
    printf("outline%s_ms=%.1f\noutline_entries=%d\n", i ? "_again" : "", now_ms() - o0, (int)o.count);
    lr_free_outline(&o);
  }

  /* Anchor -> position for one chapter: page text of every page of the longest chapter. In tall mode this is
   * one page: the glyph y of an offset IS its scroll position, and the lowest glyph is the chapter's height. */
  int32_t lfirst = first_page_of(doc, longest);
  int32_t lnext = longest + 1 < chapters ? first_page_of(doc, longest + 1) : pages;
  int64_t glyphs = 0;
  float bottom = 0, last_glyph_y1 = 0;
  t0 = now_ms();
  for (int32_t p = lfirst; p < lnext; p++) {
    lr_page_text t;
    if (lr_page_text_get(doc, p, &t) != LR_OK) die("lr_page_text_get");
    glyphs += t.count;
    if (p == lnext - 1) {
      bottom = content_bottom(&t);
      if (t.count) last_glyph_y1 = t.glyphs[t.count - 1].y1;
    }
    lr_free_page_text(&t);
  }
  printf("longest_chapter_pages=%d\nlongest_chapter_text_ms=%.1f\nlongest_chapter_glyphs=%lld\n"
         "longest_chapter_glyph_bytes=%lld\nlast_page_content_bottom_pt=%.3f\nlast_glyph_y1_pt=%.4f\n",
         (int)(lnext - lfirst), now_ms() - t0, (long long)glyphs, (long long)glyphs * (long long)sizeof(lr_glyph),
         bottom, last_glyph_y1);
  print_mem("after_chapter_text");

  /* Whole-book pass: page text of every page = what a per-chapter page-offset table (paged) or a table of
   * every chapter's content height (tall) costs when built eagerly. */
  t0 = now_ms();
  int64_t book_glyphs = 0;
  for (int32_t p = 0; p < pages; p++) {
    lr_page_text t;
    if (lr_page_text_get(doc, p, &t) != LR_OK) die("lr_page_text_get");
    book_glyphs += t.count;
    lr_free_page_text(&t);
  }
  printf("book_text_pass_ms=%.1f\nbook_glyphs=%lld\n", now_ms() - t0, (long long)book_glyphs);
  print_mem("after_book_text");
  print_multi_page_chapters(doc, chapters, pages);
  lr_doc_close(doc);

  /* Tiles on a fresh document (cold page cache): 512 px tall at 3 px/pt (a phone), at the end of the longest
   * chapter, i.e. the bottom of its last page's content. */
  float scale = 3.0f;
  int32_t tw = (int32_t)(w * scale);
  if (tw > 8192) tw = 8192;
  int32_t th = 512;
  int32_t last = lnext - 1;
  int32_t y_end = (int32_t)(bottom * scale) - th;
  if (y_end < 0) y_end = 0;
  /* Cold = first tile on a freshly opened and laid-out document: median of 3 documents. The last one stays open
   * for the warm renders. Documents 2 and 3 share MuPDF's process-wide glyph cache with the first. */
  double cold[3];
  for (int i = 0; i < 3; i++) {
    if (i) lr_doc_close(doc);
    doc = open_laid_out(path, &lp, NULL, NULL, &pages);
    cold[i] = render_ms(doc, last, scale, y_end, tw, th);
  }
  qsort(cold, 3, sizeof cold[0], cmp_double);
  double warm_end = warm_render_ms(doc, last, scale, y_end, tw, th);
  double warm_top = warm_render_ms(doc, last, scale, 0, tw, th);
  printf("tile_px=%dx%d\ntile_y_end_px=%d\ntile_cold_end_ms=%.2f\ntile_cold_end_min_max_ms=%.2f..%.2f\n"
         "tile_warm_end_ms=%.2f\ntile_warm_top_ms=%.2f\n",
         (int)tw, (int)th, (int)y_end, cold[1], cold[0], cold[2], warm_end, warm_top);
  print_mem("after_tiles");
  lr_doc_close(doc);

  /* Cache pressure, on another fresh document: the first tile of up to 8 different pages, every one cold
   * (fills the 8-slot display-list cache). */
  doc = open_laid_out(path, &lp, NULL, NULL, &pages);
  int32_t n = pages < 8 ? pages : 8;
  t0 = now_ms();
  for (int32_t i = 0; i < n; i++) {
    int32_t p = (int32_t)((int64_t)i * pages / n);
    render_ms(doc, p, scale, 0, tw, th);
  }
  printf("cold_tiles_pages=%d\ncold_tiles_ms=%.1f\n", (int)n, now_ms() - t0);
  print_mem("after_cold_tiles");
  lr_doc_close(doc);
  lr_shutdown();
  return 0;
}

/* ---------- makeepub: a minimal one-chapter EPUB (stored zip, no compression) ---------- */
static uint32_t crc32_of(const unsigned char* p, size_t n) {
  uint32_t c = 0xffffffffu;
  for (size_t i = 0; i < n; i++) {
    c ^= p[i];
    for (int k = 0; k < 8; k++) c = (c >> 1) ^ (0xedb88320u & (0u - (c & 1u)));
  }
  return ~c;
}

static void put16(FILE* f, uint32_t v) {
  fputc((int)(v & 0xff), f);
  fputc((int)((v >> 8) & 0xff), f);
}
static void put32(FILE* f, uint32_t v) {
  put16(f, v & 0xffff);
  put16(f, v >> 16);
}

typedef struct { const char* name; const char* data; size_t len; uint32_t crc, offset; } zip_entry;

static void write_zip(FILE* f, zip_entry* e, int n) {
  for (int i = 0; i < n; i++) {
    e[i].crc = crc32_of((const unsigned char*)e[i].data, e[i].len);
    e[i].offset = (uint32_t)ftell(f);
    put32(f, 0x04034b50u); put16(f, 20); put16(f, 0); put16(f, 0); put16(f, 0); put16(f, 0x21);
    put32(f, e[i].crc); put32(f, (uint32_t)e[i].len); put32(f, (uint32_t)e[i].len);
    put16(f, (uint32_t)strlen(e[i].name)); put16(f, 0);
    fputs(e[i].name, f);
    fwrite(e[i].data, 1, e[i].len, f);
  }
  uint32_t cd = (uint32_t)ftell(f);
  for (int i = 0; i < n; i++) {
    put32(f, 0x02014b50u); put16(f, 20); put16(f, 20); put16(f, 0); put16(f, 0); put16(f, 0); put16(f, 0x21);
    put32(f, e[i].crc); put32(f, (uint32_t)e[i].len); put32(f, (uint32_t)e[i].len);
    put16(f, (uint32_t)strlen(e[i].name)); put16(f, 0); put16(f, 0); put16(f, 0); put16(f, 0); put32(f, 0);
    put32(f, e[i].offset);
    fputs(e[i].name, f);
  }
  uint32_t cd_size = (uint32_t)ftell(f) - cd;
  put32(f, 0x06054b50u); put16(f, 0); put16(f, 0); put16(f, (uint32_t)n); put16(f, (uint32_t)n);
  put32(f, cd_size); put32(f, cd); put16(f, 0);
}

typedef struct { char* p; size_t len, cap; } buf;
static void buf_put(buf* b, const char* s, size_t n) {
  if (b->len + n + 1 > b->cap) {
    size_t cap = (b->len + n + 1) * 2;
    char* grown = (char*)realloc(b->p, cap);
    if (!grown) { fprintf(stderr, "lr_bench: out of memory\n"); exit(2); }
    b->p = grown;
    b->cap = cap;
  }
  memcpy(b->p + b->len, s, n);
  b->len += n;
  b->p[b->len] = 0;
}
static void buf_puts(buf* b, const char* s) { buf_put(b, s, strlen(s)); }

/* Every chapter's text as ONE xhtml file, a <p> per line of chapter text (i.e. per paragraph). */
static int makeepub(const char* path, const char* out_path) {
  if (lr_init(NULL, 0, 0) != LR_OK) die("lr_init");
  lr_doc* doc = NULL;
  if (lr_doc_open(path, &doc) != LR_OK) die("lr_doc_open");
  lr_doc_info info;
  if (lr_doc_info_get(doc, &info) != LR_OK) die("lr_doc_info_get");
  buf x = {0};
  buf_puts(&x, "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<html xmlns=\"http://www.w3.org/1999/xhtml\">"
               "<head><title>one chapter</title></head><body>\n");
  int paragraphs = 0;
  for (int32_t c = 0; c < info.chapter_count; c++) {
    int32_t len = 0;
    char* s = NULL;
    if (lr_chapter_length(doc, c, &len) != LR_OK) die("lr_chapter_length");
    if (lr_chapter_text_range(doc, c, 0, len, &s) != LR_OK) die("lr_chapter_text_range");
    for (char* line = s; *line;) {
      char* end = strchr(line, '\n');
      size_t n = end ? (size_t)(end - line) : strlen(line);
      if (n > 0) {
        buf_puts(&x, "<p>");
        for (size_t i = 0; i < n; i++) {
          char ch = line[i];
          if (ch == '&') buf_puts(&x, "&amp;");
          else if (ch == '<') buf_puts(&x, "&lt;");
          else if (ch == '>') buf_puts(&x, "&gt;");
          else buf_put(&x, &ch, 1);
        }
        buf_puts(&x, "</p>\n");
        paragraphs++;
      }
      line += n + (end ? 1 : 0);
    }
    lr_free_string(s);
  }
  buf_puts(&x, "</body></html>\n");
  lr_free_doc_info(&info);
  lr_doc_close(doc);
  lr_shutdown();

  static const char container[] =
      "<?xml version=\"1.0\"?><container version=\"1.0\" xmlns=\"urn:oasis:names:tc:opendocument:xmlns:container\">"
      "<rootfiles><rootfile full-path=\"content.opf\" media-type=\"application/oebps-package+xml\"/></rootfiles>"
      "</container>";
  static const char opf[] =
      "<?xml version=\"1.0\"?><package xmlns=\"http://www.idpf.org/2007/opf\" version=\"2.0\" "
      "unique-identifier=\"id\"><metadata xmlns:dc=\"http://purl.org/dc/elements/1.1/\"><dc:title>one chapter"
      "</dc:title><dc:identifier id=\"id\">lr-bench</dc:identifier><dc:language>en</dc:language></metadata>"
      "<manifest><item id=\"c\" href=\"c.xhtml\" media-type=\"application/xhtml+xml\"/></manifest>"
      "<spine><itemref idref=\"c\"/></spine></package>";
  static const char mimetype[] = "application/epub+zip";
  zip_entry e[4] = {
      {"mimetype", mimetype, sizeof mimetype - 1, 0, 0},
      {"META-INF/container.xml", container, sizeof container - 1, 0, 0},
      {"content.opf", opf, sizeof opf - 1, 0, 0},
      {"c.xhtml", x.p, x.len, 0, 0},
  };
  FILE* f = fopen(out_path, "wb");
  if (!f) {
    fprintf(stderr, "lr_bench: cannot write %s\n", out_path);
    return 2;
  }
  write_zip(f, e, 4);
  fclose(f);
  printf("paragraphs=%d\nxhtml_bytes=%zu\n", paragraphs, x.len);
  free(x.p);
  return 0;
}

/* ---------- maketxt ---------- */
static int maketxt(const char* path, const char* out_path) {
  if (lr_init(NULL, 0, 0) != LR_OK) die("lr_init");
  lr_doc* doc = NULL;
  if (lr_doc_open(path, &doc) != LR_OK) die("lr_doc_open");
  lr_doc_info info;
  if (lr_doc_info_get(doc, &info) != LR_OK) die("lr_doc_info_get");
  FILE* f = fopen(out_path, "wb");
  if (!f) {
    fprintf(stderr, "lr_bench: cannot write %s\n", out_path);
    return 2;
  }
  for (int32_t c = 0; c < info.chapter_count; c++) {
    int32_t len = 0;
    char* s = NULL;
    if (lr_chapter_length(doc, c, &len) != LR_OK) die("lr_chapter_length");
    if (lr_chapter_text_range(doc, c, 0, len, &s) != LR_OK) die("lr_chapter_text_range");
    fputs(s, f);
    fputs("\n\n", f);
    lr_free_string(s);
  }
  fclose(f);
  lr_free_doc_info(&info);
  lr_doc_close(doc);
  lr_shutdown();
  return 0;
}


/* ---------- textcache: what the chapter-text cache and the per-layout counting pass cost (T503) ---------- */
static void first_text(lr_doc* doc, int32_t page, const char* tag) {
  double t0 = now_ms();
  lr_page_text t;
  if (lr_page_text_get(doc, page, &t) != LR_OK) die("lr_page_text_get");
  printf("%s_page_%d_text_ms=%.1f\n", tag, (int)page, now_ms() - t0);
  lr_free_page_text(&t);
}

static int textcache(const char* path) {
  lr_test_set_post_hook(capture_post);
  if (lr_init(NULL, 2, 0) != LR_OK) die("lr_init");
  print_mem("start");
  lr_layout_params lp = {400, 700, 16, NULL};
  double open_ms, layout_ms;
  int32_t pages = 0;
  lr_doc* doc = open_laid_out(path, &lp, &open_ms, &layout_ms, &pages);
  printf("book=%s\nopen_ms=%.1f\nlayout_400x700_16_ms=%.1f\npages=%d\n", path, open_ms, layout_ms, (int)pages);
  print_mem("after_layout");
  double t0 = now_ms();
  int32_t len = 0;
  if (lr_chapter_length(doc, 0, &len) != LR_OK) die("lr_chapter_length");
  printf("chapter0_text_build_ms=%.1f\nchapter0_utf16_units=%d\nchapter0_cache_bytes_max=%lld\n", now_ms() - t0,
         (int)len, (long long)len * 6);
  print_mem("after_chapter_text");
  first_text(doc, pages / 2, "first_after_layout");  /* the counting pass of this layout */
  first_text(doc, pages / 2 + 1, "second");
  float sizes[] = {12, 20, 28};
  for (int i = 0; i < 3; i++) {
    lr_layout_params l2 = {400, 700, sizes[i], NULL};
    t0 = now_ms();
    if (lr_layout(doc, &l2, &pages) != LR_OK) die("lr_layout");
    printf("relayout_font_%g_ms=%.1f\nrelayout_font_%g_pages=%d\n", sizes[i], now_ms() - t0, sizes[i], (int)pages);
    char tag[32];
    snprintf(tag, sizeof tag, "font_%g_first", sizes[i]);
    first_text(doc, pages / 2, tag);
    snprintf(tag, sizeof tag, "font_%g_next", sizes[i]);
    first_text(doc, pages / 2 + 1, tag);
  }
  print_mem("end");
  lr_doc_close(doc);
  lr_shutdown();
  return 0;
}

int main(int argc, char** argv) {
  if (argc == 6 && strcmp(argv[1], "run") == 0)
    return run(argv[2], (float)atof(argv[3]), (float)atof(argv[4]), (float)atof(argv[5]));
  if (argc == 3 && strcmp(argv[1], "textcache") == 0) return textcache(argv[2]);
  if (argc == 4 && strcmp(argv[1], "maketxt") == 0) return maketxt(argv[2], argv[3]);
  if (argc == 4 && strcmp(argv[1], "makeepub") == 0) return makeepub(argv[2], argv[3]);
  fprintf(stderr, "usage: lr_bench run <book> <page_w_pt> <page_h_pt> <font_pt>\n"
                  "       lr_bench maketxt <book> <out.txt>\n"
                  "       lr_bench makeepub <book> <out.epub>\n"
                  "       lr_bench textcache <book>\n");
  return 1;
}
