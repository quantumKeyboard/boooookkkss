/*
 * C tests for libreader (run by `bash scripts/verify.sh --native` through CTest).
 *   lr_tests            run every case
 *   lr_tests <case>     run one case (CTest registers one entry per case)
 * Fixture expectations come from fixtures/expected.json (generated into lr_fixtures_gen.h).
 */
#include "libreader.h"
#include "lr_fixtures_gen.h"
#include "lr_test_api.h"
#include "lr_test_threads.h"

#include "dart_native_api.h"

#ifdef _WIN32
#  define WIN32_LEAN_AND_MEAN
#  include <windows.h>
#endif

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* ---------- tiny harness ---------- */
static int g_failures;

#define CHECK(cond)                                                                 \
  do {                                                                              \
    if (!(cond)) {                                                                  \
      fprintf(stderr, "%s:%d: CHECK failed: %s\n", __FILE__, __LINE__, #cond);      \
      g_failures++;                                                                 \
    }                                                                               \
  } while (0)

#define CHECK_STATUS(expr, want)                                                    \
  do {                                                                              \
    lr_status got_ = (expr);                                                        \
    if (got_ != (want)) {                                                           \
      fprintf(stderr, "%s:%d: %s returned %d, want %d (last error: \"%s\")\n",      \
              __FILE__, __LINE__, #expr, (int)got_, (int)(want), lr_last_error());  \
      g_failures++;                                                                 \
    }                                                                               \
  } while (0)

/* A failure must always leave a message behind. */
#define CHECK_FAILS_WITH(expr, want)                                                \
  do {                                                                              \
    CHECK_STATUS(expr, want);                                                       \
    CHECK(lr_last_error() != NULL && lr_last_error()[0] != '\0');                   \
  } while (0)

static char g_path[1024];
static const char* fixture(const char* name) {
  snprintf(g_path, sizeof g_path, "%s/%s", LR_FIXTURES_DIR, name);
  return g_path;
}

static void lay_out(lr_doc* doc);
static void init_or_die(void) {
  if (lr_init(NULL, 0, 0) != LR_OK) {
    fprintf(stderr, "lr_init failed: %s\n", lr_last_error());
    exit(2);
  }
}

/* ---------- cases ---------- */

static void errors_before_init(void) {
  CHECK(lr_last_error() != NULL);
  lr_doc* doc = (lr_doc*)(void*)&g_failures; /* must be reset to NULL on failure */
  CHECK_FAILS_WITH(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_E_ARG);
  CHECK(doc == NULL);
}

static void init_validates_arguments(void) {
  lr_doc* doc = NULL;
  CHECK_FAILS_WITH(lr_init(NULL, -1, 0), LR_E_ARG);
  CHECK_FAILS_WITH(lr_init(NULL, 65, 0), LR_E_ARG);
  CHECK_FAILS_WITH(lr_init(NULL, 0, -1), LR_E_ARG);
  /* A rejected lr_init leaves the library uninitialised. */
  CHECK_FAILS_WITH(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_E_ARG);

  CHECK_STATUS(lr_init(NULL, 0, 0), LR_OK);
  CHECK_STATUS(lr_init(NULL, 4, 64 << 20), LR_OK); /* repeated init (Dart hot restart) is fine */
  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_OK);
  lr_doc_close(doc);

  lr_shutdown();
  CHECK_FAILS_WITH(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_E_ARG);
  lr_shutdown(); /* a second shutdown is a no-op */
}

static void open_validates_arguments(void) {
  init_or_die();
  lr_doc* doc = (lr_doc*)(void*)&g_failures;
  CHECK_FAILS_WITH(lr_doc_open(NULL, &doc), LR_E_ARG);
  CHECK(doc == NULL);
  doc = (lr_doc*)(void*)&g_failures;
  CHECK_FAILS_WITH(lr_doc_open("", &doc), LR_E_ARG);
  CHECK(doc == NULL);
  CHECK_FAILS_WITH(lr_doc_open(fixture("text-outline.pdf"), NULL), LR_E_ARG);

  /* Every document function rejects a NULL document or NULL out-parameter. */
  lr_doc_info info;
  lr_layout_params params = {300, 400, 12, NULL};
  lr_location loc = {0, 0};
  int32_t n = 0;
  float w = 0, h = 0;
  CHECK_FAILS_WITH(lr_doc_info_get(NULL, &info), LR_E_ARG);
  CHECK_FAILS_WITH(lr_layout(NULL, &params, &n), LR_E_ARG);
  CHECK_FAILS_WITH(lr_page_to_location(NULL, 0, &loc), LR_E_ARG);
  CHECK_FAILS_WITH(lr_location_to_page(NULL, loc, &n), LR_E_ARG);
  CHECK_FAILS_WITH(lr_page_size(NULL, 0, &w, &h), LR_E_ARG);

  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_OK);
  CHECK_FAILS_WITH(lr_doc_info_get(doc, NULL), LR_E_ARG);
  CHECK_FAILS_WITH(lr_layout(doc, NULL, &n), LR_E_ARG);
  CHECK_FAILS_WITH(lr_page_to_location(doc, 0, NULL), LR_E_ARG);
  CHECK_FAILS_WITH(lr_location_to_page(doc, loc, NULL), LR_E_ARG);
  CHECK_FAILS_WITH(lr_page_size(doc, 0, NULL, &h), LR_E_ARG);
  CHECK_FAILS_WITH(lr_page_size(doc, 0, &w, NULL), LR_E_ARG);
  lr_doc_close(doc);

  lr_doc_close(NULL);       /* no-ops */
  lr_free_doc_info(NULL);
  lr_shutdown();
}

static void open_missing_file(void) {
  init_or_die();
  lr_doc* doc = (lr_doc*)(void*)&g_failures;
  CHECK_FAILS_WITH(lr_doc_open(fixture("does-not-exist.pdf"), &doc), LR_E_OPEN);
  CHECK(doc == NULL);
  lr_shutdown();
}

static lr_format format_from_name(const char* name) {
  static const struct { const char* name; lr_format fmt; } map[] = {
    {"pdf", LR_FMT_PDF}, {"epub", LR_FMT_EPUB}, {"mobi", LR_FMT_MOBI}, {"fb2", LR_FMT_FB2},
    {"xps", LR_FMT_XPS}, {"cbz", LR_FMT_CBZ},   {"image", LR_FMT_IMAGE}, {"txt", LR_FMT_TXT},
  };
  for (size_t i = 0; i < sizeof map / sizeof map[0]; i++)
    if (strcmp(map[i].name, name) == 0) return map[i].fmt;
  return LR_FMT_UNKNOWN;
}

static int is_reflowable_format(lr_format f) {
  return f == LR_FMT_EPUB || f == LR_FMT_MOBI || f == LR_FMT_FB2 || f == LR_FMT_TXT;
}

static int file_exists(const char* path) {
  FILE* f = fopen(path, "rb");
  if (f) fclose(f);
  return f != NULL;
}

/* Opens every entry of fixtures/expected.json and checks it against the expectations there. */
static void fixtures(void) {
  init_or_die();
  CHECK(LR_FIXTURE_COUNT > 0);
  printf("%-28s %-6s %-6s %-10s %-8s %-8s %-5s %s\n", "fixture", "format", "status", "reflowable", "chapters",
         "pages", "text", "title");
  for (int i = 0; i < LR_FIXTURE_COUNT; i++) {
    const lr_fixture* fx = &lr_fixtures[i];
    const char* path = fixture(fx->file);
    if (!file_exists(path)) {
      fprintf(stderr, "fixture missing: %s\n", path);
      g_failures++;
      continue;
    }
    lr_doc* doc = (lr_doc*)(void*)&g_failures;
    lr_status st = lr_doc_open(path, &doc);
    if (strcmp(fx->expect_open, "error") == 0) {
      CHECK_FAILS_WITH(st, LR_E_OPEN);
      CHECK(doc == NULL);
      printf("%-28s %-6s %-6d (%s)\n", fx->file, fx->format, (int)st, lr_last_error());
      continue;
    }
    if (fx->password) {
      CHECK_FAILS_WITH(st, LR_E_PASSWORD);
      CHECK(doc == NULL);
      printf("%-28s %-6s %-6d (%s)\n", fx->file, fx->format, (int)st, lr_last_error());
      continue;
    }
    CHECK_STATUS(st, LR_OK);
    if (st != LR_OK) {
      fprintf(stderr, "  while opening %s\n", fx->file);
      continue;
    }
    lr_doc_info info;
    CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
    if (info.reflowable) {
      CHECK(info.page_count == 0 && info.chapter_count == 0); /* not laid out yet */
      lr_free_doc_info(&info);
      lay_out(doc);
      CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
    }
    lr_format want = format_from_name(fx->format);
    if (info.format != want)
      fprintf(stderr, "  %s: format %d, want %d (%s)\n", fx->file, (int)info.format, (int)want, fx->format);
    CHECK(want != LR_FMT_UNKNOWN && info.format == want);
    CHECK(info.reflowable == is_reflowable_format(want));
    CHECK(info.page_count > 0);
    CHECK(info.chapter_count > 0);
    if (!info.reflowable) CHECK(info.chapter_count == info.page_count);
    if (fx->pages >= 0) CHECK(info.page_count == fx->pages);
    if (fx->has_text_layer >= 0) {
      if (info.has_text_layer != fx->has_text_layer)
        fprintf(stderr, "  %s: has_text_layer %d, want %d\n", fx->file, (int)info.has_text_layer, fx->has_text_layer);
      CHECK(info.has_text_layer == fx->has_text_layer);
    }
    printf("%-28s %-6s %-6d %-10d %-8d %-8d %-5d %s\n", fx->file, fx->format, (int)st, (int)info.reflowable,
           (int)info.chapter_count, (int)info.page_count, (int)info.has_text_layer, info.title ? info.title : "-");
    lr_free_doc_info(&info);
    CHECK(info.title == NULL && info.author == NULL);
    lr_free_doc_info(&info); /* freeing twice is safe */
    lr_doc_close(doc);
  }
  lr_shutdown();
}

static void fixed_layout_pages_map_one_to_one(void) {
  init_or_die();
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_OK);
  if (!doc) return;
  for (int32_t p = 0; p < 3; p++) {
    lr_location loc = {-1, -1};
    int32_t back = -1;
    CHECK_STATUS(lr_page_to_location(doc, p, &loc), LR_OK);
    CHECK(loc.chapter == p && loc.page_in_chapter == 0);
    CHECK_STATUS(lr_location_to_page(doc, loc, &back), LR_OK);
    CHECK(back == p);
  }
  lr_location bad[] = {{3, 0}, {-1, 0}, {0, 1}, {1, -1}};
  for (size_t i = 0; i < sizeof bad / sizeof bad[0]; i++) {
    int32_t out = -7;
    CHECK_FAILS_WITH(lr_location_to_page(doc, bad[i], &out), LR_E_RANGE);
    CHECK(out == -7);
  }
  lr_location loc;
  CHECK_FAILS_WITH(lr_page_to_location(doc, 3, &loc), LR_E_RANGE);
  CHECK_FAILS_WITH(lr_page_to_location(doc, -1, &loc), LR_E_RANGE);

  /* Layout is a no-op for fixed documents. */
  lr_layout_params params = {200, 300, 30, "body{margin:5em}"};
  int32_t n = -1;
  CHECK_STATUS(lr_layout(doc, &params, &n), LR_OK);
  CHECK(n == 3);
  lr_doc_close(doc);
  lr_shutdown();
}

static int32_t layout_pages(lr_doc* doc, float w, float h, float font, const char* css) {
  lr_layout_params params = {w, h, font, css};
  int32_t n = -1;
  CHECK_STATUS(lr_layout(doc, &params, &n), LR_OK);
  return n;
}

/* A reflowable document opens without pages (proposal 317): give it a layout like the app does. Fixed ones are left. */
static void lay_out(lr_doc* doc) {
  lr_doc_info info;
  if (lr_doc_info_get(doc, &info) != LR_OK) return;
  int reflowable = info.reflowable;
  lr_free_doc_info(&info);
  if (reflowable) layout_pages(doc, 400, 600, 12, NULL);
}

static void reflowable_layout(void) {
  init_or_die();
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("alice-in-wonderland.epub"), &doc), LR_OK);
  if (!doc) return;

  int32_t base = layout_pages(doc, 400, 600, 12, NULL);
  CHECK(base > 1);
  CHECK(layout_pages(doc, 400, 600, 24, NULL) > base);                    /* bigger font -> more pages */
  CHECK(layout_pages(doc, 200, 300, 12, NULL) > base);                    /* smaller page -> more pages */
  CHECK(layout_pages(doc, 400, 1e6f, 12, NULL) < base);                   /* tall page -> fewer pages */
  CHECK(layout_pages(doc, 400, 600, 12, "body { margin: 0 6em !important; }") > base); /* user CSS applies */
  CHECK(layout_pages(doc, 400, 600, 12, "}{ ;;; @@ not css") > 0);        /* junk CSS does not break layout */

  int32_t n = layout_pages(doc, 300, 450, 14, NULL);
  lr_doc_info info;
  CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
  CHECK(info.page_count == n);
  CHECK(info.chapter_count > 1 && info.chapter_count <= n);
  lr_free_doc_info(&info);

  /* Every page maps to a location and back; chapters never go backwards. */
  int32_t prev_chapter = 0;
  for (int32_t p = 0; p < n; p++) {
    lr_location loc = {-1, -1};
    int32_t back = -1;
    CHECK_STATUS(lr_page_to_location(doc, p, &loc), LR_OK);
    CHECK(loc.chapter >= prev_chapter && loc.chapter < info.chapter_count && loc.page_in_chapter >= 0);
    CHECK_STATUS(lr_location_to_page(doc, loc, &back), LR_OK);
    if (back != p) {
      fprintf(stderr, "  page %d -> {%d,%d} -> %d\n", (int)p, (int)loc.chapter, (int)loc.page_in_chapter, (int)back);
      g_failures++;
      break;
    }
    if (loc.chapter != prev_chapter) CHECK(loc.page_in_chapter == 0); /* a new chapter starts a new page */
    prev_chapter = loc.chapter;
  }
  lr_location last;
  CHECK_STATUS(lr_page_to_location(doc, n - 1, &last), LR_OK);
  last.page_in_chapter++;
  int32_t scratch = -1;
  CHECK_FAILS_WITH(lr_location_to_page(doc, last, &scratch), LR_E_RANGE);
  lr_location past = {info.chapter_count, 0};
  CHECK_FAILS_WITH(lr_location_to_page(doc, past, &scratch), LR_E_RANGE);
  CHECK_FAILS_WITH(lr_page_to_location(doc, info.page_count, &last), LR_E_RANGE);

  /* Invalid params are rejected and leave the layout alone. */
  int32_t untouched = -9;
  lr_layout_params bad[] = {
    {0, 600, 12, NULL}, {400, -1, 12, NULL}, {400, 600, 0, NULL}, {(float)NAN, 600, 12, NULL},
    {400, (float)INFINITY, 12, NULL},
  };
  for (size_t i = 0; i < sizeof bad / sizeof bad[0]; i++)
    CHECK_FAILS_WITH(lr_layout(doc, &bad[i], &untouched), LR_E_ARG);
  CHECK(untouched == -9);
  CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
  CHECK(info.page_count == n);
  lr_free_doc_info(&info);

  lr_doc_close(doc);
  lr_shutdown();
}

static void page_size_and_range(void) {
  init_or_die();
  lr_doc* doc = NULL;
  float w = -1, h = -1;

  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_OK);
  if (doc) {
    CHECK_STATUS(lr_page_size(doc, 0, &w, &h), LR_OK);
    CHECK(w > 100 && w < 2000 && h > 100 && h < 2000);
    CHECK_STATUS(lr_page_size(doc, 2, &w, &h), LR_OK);
    w = h = -1;
    CHECK_FAILS_WITH(lr_page_size(doc, 3, &w, &h), LR_E_RANGE);
    CHECK_FAILS_WITH(lr_page_size(doc, -1, &w, &h), LR_E_RANGE);
    CHECK(w == -1 && h == -1);
    lr_doc_close(doc);
  }

  /* Reflowable pages take the layout size. */
  CHECK_STATUS(lr_doc_open(fixture("story.fb2"), &doc), LR_OK);
  if (doc) {
    lr_layout_params params = {321, 456, 12, NULL};
    int32_t n = 0;
    CHECK_STATUS(lr_layout(doc, &params, &n), LR_OK);
    CHECK_STATUS(lr_page_size(doc, n - 1, &w, &h), LR_OK);
    CHECK(fabsf(w - 321) < 0.5f && fabsf(h - 456) < 0.5f);
    lr_doc_close(doc);
  }
  lr_shutdown();
}

static int write_file(const char* path, const void* data, size_t len) {
  FILE* f = fopen(path, "wb");
  if (!f) return 0;
  size_t wrote = len ? fwrite(data, 1, len, f) : 0;
  fclose(f);
  return wrote == len;
}

/* Writes the first `percent` of a fixture to tmp/<name>. */
static int write_truncated(const char* fixture_name, int percent, const char* out_path) {
  FILE* f = fopen(fixture(fixture_name), "rb");
  if (!f) return 0;
  fseek(f, 0, SEEK_END);
  long size = ftell(f);
  fseek(f, 0, SEEK_SET);
  size_t keep = (size_t)(size * percent / 100);
  char* buf = (char*)malloc(keep ? keep : 1);
  size_t got = buf ? fread(buf, 1, keep, f) : 0;
  fclose(f);
  int ok = buf && got == keep && write_file(out_path, buf, keep);
  free(buf);
  return ok;
}

/* Damaged inputs: any status is acceptable except a crash; a failure carries a message, a success is usable. */
static void garbage_inputs_do_not_crash(void) {
  init_or_die();
  static char paths[12][1024];
  int count = 0;
  unsigned char noise[4096];
  unsigned int seed = 12345u;
  for (size_t i = 0; i < sizeof noise; i++) {
    seed = seed * 1103515245u + 12345u;
    noise[i] = (unsigned char)(seed >> 16);
  }
  const char* names[] = {"empty.pdf", "noise.pdf", "noise.epub", "noise.cbz", "header-only.pdf"};
  const void* data[] = {"", noise, noise, noise, "%PDF-1.7\n"};
  size_t lens[] = {0, sizeof noise, sizeof noise, sizeof noise, 9};
  for (int i = 0; i < 5; i++) {
    snprintf(paths[count], sizeof paths[count], "%s/%s", LR_TEST_TMP_DIR, names[i]);
    CHECK(write_file(paths[count], data[i], lens[i]));
    count++;
  }
  const struct { const char* src; int percent; const char* name; } cuts[] = {
    {"text-outline.pdf", 50, "half.pdf"},  {"text-outline.pdf", 10, "tenth.pdf"},
    {"alice-in-wonderland.epub", 40, "part.epub"}, {"alice-in-wonderland.mobi", 30, "part.mobi"},
    {"comic.cbz", 50, "half.cbz"}, {"story.fb2", 50, "half.fb2"},
  };
  for (size_t i = 0; i < sizeof cuts / sizeof cuts[0]; i++) {
    snprintf(paths[count], sizeof paths[count], "%s/%s", LR_TEST_TMP_DIR, cuts[i].name);
    CHECK(write_truncated(cuts[i].src, cuts[i].percent, paths[count]));
    count++;
  }

  for (int i = 0; i < count; i++) {
    lr_doc* doc = (lr_doc*)(void*)&g_failures;
    lr_status st = lr_doc_open(paths[i], &doc);
    printf("  %-60s -> %d %s\n", paths[i], (int)st, st == LR_OK ? "" : lr_last_error());
    if (st != LR_OK) {
      CHECK(st == LR_E_OPEN || st == LR_E_PASSWORD);
      CHECK(lr_last_error()[0] != '\0');
      CHECK(doc == NULL);
      continue;
    }
    lay_out(doc);
    lr_doc_info info;
    CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
    CHECK(info.page_count > 0);
    for (int32_t p = 0; p < info.page_count && p < 4; p++) {
      float w, h;
      lr_page_size(doc, p, &w, &h); /* may fail on a damaged page; must not crash */
    }
    lr_free_doc_info(&info);
    lr_doc_close(doc);
  }

  /* A structurally valid PDF with an empty page tree has nothing to show: it is an open error. */
  const char* no_pages =
      "%PDF-1.4\n1 0 obj <</Type /Catalog /Pages 2 0 R>> endobj\n"
      "2 0 obj <</Type /Pages /Kids [] /Count 0>> endobj\n"
      "trailer <</Root 1 0 R>>\n%%EOF\n";
  char path[1024];
  snprintf(path, sizeof path, "%s/no-pages.pdf", LR_TEST_TMP_DIR);
  CHECK(write_file(path, no_pages, strlen(no_pages)));
  lr_doc* doc = (lr_doc*)(void*)&g_failures;
  CHECK_FAILS_WITH(lr_doc_open(path, &doc), LR_E_OPEN);
  CHECK(doc == NULL);
  lr_shutdown();
}

static void text_file_opens_as_txt(void) {
  init_or_die();
  char path[1024];
  snprintf(path, sizeof path, "%s/note.txt", LR_TEST_TMP_DIR);
  const char* text = "A plain text note.\n\nIt has two paragraphs and no markup at all.\n";
  CHECK(write_file(path, text, strlen(text)));
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(path, &doc), LR_OK);
  if (doc) {
    lr_doc_info info;
    CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
    CHECK(info.format == LR_FMT_TXT);
    CHECK(info.reflowable == 1);
    CHECK(info.has_text_layer == 1);
    printf("note.txt: format %d reflowable %d chapters %d pages %d\n", (int)info.format, (int)info.reflowable,
           (int)info.chapter_count, (int)info.page_count);
    lr_free_doc_info(&info);
    lr_doc_close(doc);
  }
  lr_shutdown();
}

static void image_file_opens_as_image(void) {
  init_or_die();
  char path[1024];
  snprintf(path, sizeof path, "%s/tiny.pbm", LR_TEST_TMP_DIR);
  const char* pbm = "P1\n4 4\n1 0 0 1\n0 1 1 0\n0 1 1 0\n1 0 0 1\n";
  CHECK(write_file(path, pbm, strlen(pbm)));
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(path, &doc), LR_OK);
  if (doc) {
    lr_doc_info info;
    CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
    CHECK(info.format == LR_FMT_IMAGE);
    CHECK(info.reflowable == 0 && info.page_count == 1 && info.chapter_count == 1);
    CHECK(info.has_text_layer == 0);
    lr_free_doc_info(&info);
    lr_doc_close(doc);
  }
  lr_shutdown();
}

/* has_text_layer must not judge a document by an empty first page (e.g. a blank cover). */
static void text_layer_probe_looks_past_blank_pages(void) {
  init_or_die();
  const char* pdf =
      "%PDF-1.4\n"
      "1 0 obj <</Type /Catalog /Pages 2 0 R>> endobj\n"
      "2 0 obj <</Type /Pages /Kids [3 0 R 4 0 R] /Count 2 /MediaBox [0 0 200 200]>> endobj\n"
      "3 0 obj <</Type /Page /Parent 2 0 R>> endobj\n"
      "4 0 obj <</Type /Page /Parent 2 0 R /Contents 5 0 R"
      " /Resources <</Font <</F1 6 0 R>>>>>> endobj\n"
      "5 0 obj <</Length 36>> stream\nBT /F1 12 Tf 20 100 Td (Hello) Tj ET\nendstream endobj\n"
      "6 0 obj <</Type /Font /Subtype /Type1 /BaseFont /Helvetica>> endobj\n"
      "trailer <</Root 1 0 R>>\n%%EOF\n";
  char path[1024];
  snprintf(path, sizeof path, "%s/blank-first-page.pdf", LR_TEST_TMP_DIR);
  CHECK(write_file(path, pdf, strlen(pdf)));
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(path, &doc), LR_OK);
  if (doc) {
    lr_doc_info info;
    CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
    CHECK(info.page_count == 2);
    CHECK(info.has_text_layer == 1);
    lr_free_doc_info(&info);
    lr_doc_close(doc);
  }
  lr_shutdown();
}

static void metadata_title_and_author(void) {
  init_or_die();
  lr_doc* doc = NULL;
  lr_doc_info info;
  CHECK_STATUS(lr_doc_open(fixture("pride-and-prejudice.epub"), &doc), LR_OK);
  if (doc) {
    CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
    CHECK(info.title && strcmp(info.title, "Pride and Prejudice") == 0);
    CHECK(info.author && strstr(info.author, "Austen") != NULL);
    lr_free_doc_info(&info);
    lr_doc_close(doc);
  }

  /* A title longer than any small fixed buffer comes back whole. */
  char title[301];
  for (int i = 0; i < 300; i++) title[i] = (char)('a' + i % 26);
  title[300] = '\0';
  char fb2[1024];
  snprintf(fb2, sizeof fb2,
           "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
           "<FictionBook xmlns=\"http://www.gribuser.ru/xml/fictionbook/2.0\"><description><title-info>"
           "<author><first-name>Ada</first-name><last-name>Lovelace</last-name></author>"
           "<book-title>%s</book-title></title-info></description>"
           "<body><section><p>Short body.</p></section></body></FictionBook>\n",
           title);
  char path[1024];
  snprintf(path, sizeof path, "%s/long-title.fb2", LR_TEST_TMP_DIR);
  CHECK(write_file(path, fb2, strlen(fb2)));
  CHECK_STATUS(lr_doc_open(path, &doc), LR_OK);
  if (doc) {
    CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
    CHECK(info.title && strcmp(info.title, title) == 0);
    CHECK(info.author && strcmp(info.author, "Ada Lovelace") == 0);
    lr_free_doc_info(&info);
    lr_doc_close(doc);
  }
  lr_shutdown();
}

static char g_thread_initial[64];
static char g_thread_after[512];

static void other_thread(void* arg) {
  (void)arg;
  snprintf(g_thread_initial, sizeof g_thread_initial, "%s", lr_last_error());
  lr_doc* doc = NULL;
  lr_doc_open(fixture("does-not-exist.epub"), &doc);
  snprintf(g_thread_after, sizeof g_thread_after, "%s", lr_last_error());
}

static void last_error_is_thread_local(void) {
  init_or_die();
  CHECK_FAILS_WITH(lr_init(NULL, -1, 0), LR_E_ARG);
  char mine[512];
  snprintf(mine, sizeof mine, "%s", lr_last_error());
  CHECK(lr_test_run_in_thread(other_thread, NULL) == 0);
  CHECK(g_thread_initial[0] == '\0');                 /* the other thread does not see this thread's error */
  CHECK(g_thread_after[0] != '\0');                   /* ...and gets its own */
  CHECK(strcmp(g_thread_after, mine) != 0);
  CHECK(strcmp(lr_last_error(), mine) == 0);          /* this thread's message is untouched */
  lr_shutdown();
}

static void shutdown_with_open_document(void) {
  init_or_die();
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("pride-and-prejudice.epub"), &doc), LR_OK);
  if (!doc) return;
  lr_shutdown();
  /* The document keeps working after shutdown and is released by close. */
  lr_doc_info info;
  CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
  lr_free_doc_info(&info);
  CHECK(layout_pages(doc, 300, 400, 12, NULL) > 0);
  float w, h;
  CHECK_STATUS(lr_page_size(doc, 0, &w, &h), LR_OK);
  lr_doc_close(doc);

  lr_doc* again = NULL;
  CHECK_FAILS_WITH(lr_doc_open(fixture("story.fb2"), &again), LR_E_ARG);
  init_or_die();
  CHECK_STATUS(lr_doc_open(fixture("story.fb2"), &again), LR_OK);

  /* Shutdown and re-init while a document is open, then close it under the new init. */
  lr_shutdown();
  init_or_die();
  lr_doc* third = NULL;
  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &third), LR_OK);
  CHECK_STATUS(lr_doc_info_get(again, &info), LR_OK);
  lr_free_doc_info(&info);
  lr_doc_close(again);
  lr_shutdown();
  lr_doc_close(third); /* last document: releases the base context */
  CHECK_FAILS_WITH(lr_doc_open(fixture("story.fb2"), &again), LR_E_ARG);
}

/* Opens a file for writing by UTF-8 path (fopen on Windows would use the ANSI code page). */
static FILE* fopen_utf8_for_write(const char* utf8_path) {
#ifdef _WIN32
  wchar_t wide[1024];
  if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, utf8_path, -1, wide, 1024)) return NULL;
  return _wfopen(wide, L"wb");
#else
  return fopen(utf8_path, "wb");
#endif
}

/* Paths are UTF-8 (libreader.h): a non-ASCII file name must open. */
static void utf8_path(void) {
  init_or_die();
  char path[1024];
  /* "Bücher 本.pdf" */
  snprintf(path, sizeof path, "%s/B\xC3\xBC" "cher \xE6\x9C\xAC.pdf", LR_TEST_TMP_DIR);
  FILE* in = fopen(fixture("text-outline.pdf"), "rb");
  FILE* out = fopen_utf8_for_write(path);
  CHECK(in && out);
  if (in && out) {
    char buf[8192];
    size_t got;
    while ((got = fread(buf, 1, sizeof buf, in)) > 0) fwrite(buf, 1, got, out);
  }
  if (in) fclose(in);
  if (out) fclose(out);
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(path, &doc), LR_OK);
  if (doc) {
    lr_doc_info info;
    CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
    CHECK(info.format == LR_FMT_PDF && info.page_count == 3);
    lr_free_doc_info(&info);
    lr_doc_close(doc);
  }
  lr_shutdown();
}

/* ---------- concurrency ---------- */
/* Worker threads must not touch g_failures (not atomic): each records its own failures. */
typedef struct {
  int id;
  lr_doc* shared;        /* NULL: open own documents */
  int failures;
  char first_error[256];
} worker;

static void worker_fail(worker* w, const char* what, lr_status st) {
  if (w->failures++ == 0)
    snprintf(w->first_error, sizeof w->first_error, "%s -> %d (%s)", what, (int)st, lr_last_error());
}

#define WORKER_EXPECT_OK(w, expr)                 \
  do {                                            \
    lr_status st_ = (expr);                       \
    if (st_ != LR_OK) worker_fail((w), #expr, st_); \
  } while (0)

/* Exercises one document: info, a thread-specific layout, mapping of every page, page sizes. */
static void exercise_doc(worker* w, lr_doc* doc, int iteration) {
  lr_doc_info info;
  WORKER_EXPECT_OK(w, lr_doc_info_get(doc, &info));
  lr_free_doc_info(&info);
  lr_layout_params params = {(float)(250 + 10 * w->id + iteration), 380, (float)(10 + w->id % 4), NULL};
  int32_t n = 0;
  WORKER_EXPECT_OK(w, lr_layout(doc, &params, &n));
  if (n <= 0) worker_fail(w, "page count after layout", LR_E_INTERNAL);
  float width, height;
  WORKER_EXPECT_OK(w, lr_page_size(doc, 0, &width, &height));
  if (!w->shared) { /* with a shared doc another thread may re-layout between these calls */
    for (int32_t p = 0; p < n; p += 7) {
      lr_location loc;
      int32_t back = -1;
      WORKER_EXPECT_OK(w, lr_page_to_location(doc, p, &loc));
      WORKER_EXPECT_OK(w, lr_location_to_page(doc, loc, &back));
      if (back != p) worker_fail(w, "page round trip", LR_E_INTERNAL);
    }
    WORKER_EXPECT_OK(w, lr_page_size(doc, n - 1, &width, &height));
  }
}

static void own_documents_worker(void* arg) {
  static const char* files[] = {"pride-and-prejudice.epub", "alice-in-wonderland.epub", "alice-in-wonderland.mobi",
                                "story.fb2", "text-outline.pdf", "comic.cbz"};
  worker* w = (worker*)arg;
  char path[1024];
  for (int it = 0; it < 4; it++) {
    const char* file = files[(w->id + it) % (sizeof files / sizeof files[0])];
    snprintf(path, sizeof path, "%s/%s", LR_FIXTURES_DIR, file);
    lr_doc* doc = NULL;
    WORKER_EXPECT_OK(w, lr_doc_open(path, &doc));
    if (!doc) continue;
    exercise_doc(w, doc, it);
    lr_doc_close(doc);
  }
}

static void shared_document_worker(void* arg) {
  worker* w = (worker*)arg;
  for (int it = 0; it < 15; it++) exercise_doc(w, w->shared, it);
}

static void run_workers(int n, void (*fn)(void*), lr_doc* shared) {
  worker workers[8];
  void* args[8];
  for (int i = 0; i < n; i++) {
    memset(&workers[i], 0, sizeof workers[i]);
    workers[i].id = i;
    workers[i].shared = shared;
    args[i] = &workers[i];
  }
  CHECK(lr_test_run_parallel(n, fn, args) == 0);
  for (int i = 0; i < n; i++) {
    if (workers[i].failures) fprintf(stderr, "  worker %d: %d failures, first: %s\n", i, workers[i].failures,
                                     workers[i].first_error);
    CHECK(workers[i].failures == 0);
  }
}

/* Different documents on different threads at once (MuPDF's shared store, fonts and glyph cache under load). */
static void parallel_documents(void) {
  init_or_die();
  run_workers(6, own_documents_worker, NULL);
  lr_shutdown();
}

/* One document used from several threads at once: calls are serialised per document. */
static void shared_document_across_threads(void) {
  init_or_die();
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("alice-in-wonderland.epub"), &doc), LR_OK);
  if (doc) {
    run_workers(4, shared_document_worker, doc);
    lr_doc_close(doc);
  }
  lr_shutdown();
}

/* ---------- async rendering ---------- */
/* Every result libreader posts lands here (through lr_test_set_post_hook), guarded by the test monitor. */
typedef struct {
  int64_t port, id, status, w, h, stride, addr;
  uint64_t thread;
} posted;

#define MAX_POSTED 8192
static posted g_posted[MAX_POSTED];
static int g_posted_count;
static int g_posted_malformed;
static int g_posted_overflow;
static int64_t g_gate_id = -1; /* a post for this request id blocks until the gate opens */
static int g_gate_open = 1;
static int g_gate_reached;
static int g_post_accepts = 1; /* 0: the hook reports a closed port */
static uint64_t g_main_thread;

static bool capture_post(int64_t port, Dart_CObject* msg) {
  posted p;
  memset(&p, 0, sizeof p);
  p.port = port;
  p.thread = lr_test_thread_id();
  int64_t v[6] = {0};
  int ok = msg && msg->type == Dart_CObject_kArray && msg->value.as_array.length == 6;
  for (int i = 0; ok && i < 6; i++) {
    Dart_CObject* item = msg->value.as_array.values[i];
    if (!item || item->type != Dart_CObject_kInt64) ok = 0;
    else v[i] = item->value.as_int64;
  }
  p.id = v[0];
  p.status = v[1];
  p.w = v[2];
  p.h = v[3];
  p.stride = v[4];
  p.addr = v[5];

  lr_test_lock();
  if (ok && p.id == g_gate_id) {
    g_gate_reached = 1;
    lr_test_notify_all();
    while (!g_gate_open) lr_test_wait(100);
  }
  if (!ok) g_posted_malformed++;
  else if (g_posted_count < MAX_POSTED) g_posted[g_posted_count++] = p;
  else g_posted_overflow++;
  int accepts = g_post_accepts;
  lr_test_notify_all();
  lr_test_unlock();
  return accepts != 0;
}

static void reset_posts(void) {
  lr_test_lock();
  g_posted_count = g_posted_malformed = g_posted_overflow = 0;
  g_gate_id = -1;
  g_gate_open = 1;
  g_gate_reached = 0;
  g_post_accepts = 1;
  lr_test_unlock();
}

/* Waits until at least n results were posted (or timeout); returns the count. */
static int wait_posts(int n, int timeout_ms) {
  uint64_t end = lr_test_now_ms() + (uint64_t)timeout_ms;
  lr_test_lock();
  while (g_posted_count + g_posted_malformed < n && lr_test_now_ms() < end) lr_test_wait(50);
  int got = g_posted_count;
  lr_test_unlock();
  return got;
}

static void close_gate(int64_t id) {
  lr_test_lock();
  g_gate_id = id;
  g_gate_open = 0;
  g_gate_reached = 0;
  lr_test_unlock();
}

static int wait_gate_reached(int timeout_ms) {
  uint64_t end = lr_test_now_ms() + (uint64_t)timeout_ms;
  lr_test_lock();
  while (!g_gate_reached && lr_test_now_ms() < end) lr_test_wait(50);
  int reached = g_gate_reached;
  lr_test_unlock();
  return reached;
}

static void open_gate(void) {
  lr_test_lock();
  g_gate_open = 1;
  lr_test_notify_all();
  lr_test_unlock();
}

/* Call only once posting has settled. Returns the single post for id (NULL if none; counts duplicates). */
static const posted* post_for(int64_t id, int* how_many) {
  const posted* found = NULL;
  int n = 0;
  for (int i = 0; i < g_posted_count; i++)
    if (g_posted[i].id == id) {
      found = &g_posted[i];
      n++;
    }
  if (how_many) *how_many = n;
  return found;
}

static void free_posted_pixels(void) {
  for (int i = 0; i < g_posted_count; i++) {
    lr_free_pixels(g_posted[i].addr);
    g_posted[i].addr = 0;
  }
}

static void check_no_malformed_posts(void) {
  CHECK(g_posted_malformed == 0);
  CHECK(g_posted_overflow == 0);
}

/* HarfBuzz's permanent statics (a few per language/script shaped); anything beyond this is a leak. */
#define MAX_HARFBUZZ_STATIC_BLOCKS 32

/* After lr_shutdown with every document closed and every buffer freed nothing may be left (but HarfBuzz's
 * statics, see lr_test_api.h). Returns the FreeType/HarfBuzz residue. */
static int64_t check_all_released(void) {
  lr_test_counts c;
  lr_test_get_counts(&c);
  printf("  live after shutdown: mupdf_blocks=%lld mupdf_ft_blocks=%lld pixel_buffers=%lld jobs=%lld docs=%lld "
         "text_buffers=%lld\n",
         (long long)c.mupdf_blocks, (long long)c.mupdf_ft_blocks, (long long)c.pixel_buffers, (long long)c.jobs,
         (long long)c.docs, (long long)c.text_buffers);
  if (c.mupdf_blocks || c.pixel_buffers || c.jobs || c.docs || c.text_buffers ||
      c.mupdf_ft_blocks > MAX_HARFBUZZ_STATIC_BLOCKS)
    fprintf(stderr,
            "  LEAK: mupdf_blocks=%lld mupdf_ft_blocks=%lld pixel_buffers=%lld jobs=%lld docs=%lld text_buffers=%lld\n",
            (long long)c.mupdf_blocks, (long long)c.mupdf_ft_blocks, (long long)c.pixel_buffers, (long long)c.jobs,
            (long long)c.docs, (long long)c.text_buffers);
  CHECK(c.mupdf_blocks == 0 && c.pixel_buffers == 0 && c.jobs == 0 && c.docs == 0 && c.text_buffers == 0);
  CHECK(c.mupdf_ft_blocks >= 0 && c.mupdf_ft_blocks <= MAX_HARFBUZZ_STATIC_BLOCKS);
  return c.mupdf_ft_blocks;
}

static void init_async(int32_t workers) {
  reset_posts();
  g_main_thread = lr_test_thread_id();
  lr_test_set_post_hook(capture_post);
  if (lr_init(NULL, workers, 0) != LR_OK) {
    fprintf(stderr, "lr_init failed: %s\n", lr_last_error());
    exit(2);
  }
}

static lr_tile_request tile(int32_t page, float scale, int32_t x, int32_t y, int32_t w, int32_t h, int invert,
                            uint32_t bg) {
  lr_tile_request r;
  memset(&r, 0, sizeof r);
  r.page = page;
  r.scale = scale;
  r.x = x;
  r.y = y;
  r.w = w;
  r.h = h;
  r.invert_text = invert;
  r.background_rgba = bg;
  return r;
}

#define TEST_PORT 4242

/* Renders one tile and waits for its result. Returns the pixels (caller frees) or NULL. */
static const unsigned char* render_sync(lr_doc* doc, lr_tile_request r, int64_t id, const posted** out) {
  int before = wait_posts(0, 0);
  CHECK_STATUS(lr_render_tile_async(doc, &r, id, TEST_PORT), LR_OK);
  CHECK(wait_posts(before + 1, 30000) == before + 1);
  lr_test_lock();
  const posted* p = post_for(id, NULL);
  lr_test_unlock();
  if (out) *out = p;
  if (!p) return NULL;
  if (p->status != LR_OK) {
    fprintf(stderr, "  render id %lld -> status %lld\n", (long long)id, (long long)p->status);
    return NULL;
  }
  return (const unsigned char*)(intptr_t)p->addr;
}

static const unsigned char* pixel_at(const unsigned char* px, int stride, int x, int y) {
  return px + (size_t)y * stride + (size_t)x * 4;
}

static int within(int got, int want, int tolerance) { return got >= want - tolerance && got <= want + tolerance; }

static int rgba_near(const unsigned char* p, int r, int g, int b, int a, int tolerance) {
  return within(p[0], r, tolerance) && within(p[1], g, tolerance) && within(p[2], b, tolerance) &&
         within(p[3], a, tolerance);
}

static void print_px(const char* what, const unsigned char* p) {
  fprintf(stderr, "  %s = (%d,%d,%d,%d)\n", what, p[0], p[1], p[2], p[3]);
}

/* A tile of page 0 of every fixture that opens, rendered on a worker thread and holding visible content. */
static void render_tile_from_every_fixture(void) {
  init_async(2);
  int rendered = 0;
  for (int i = 0; i < LR_FIXTURE_COUNT; i++) {
    const lr_fixture* fx = &lr_fixtures[i];
    lr_doc* doc = NULL;
    if (lr_doc_open(fixture(fx->file), &doc) != LR_OK) {
      CHECK(strcmp(fx->expect_open, "error") == 0 || fx->password != NULL);
      continue;
    }
    int32_t pages = is_reflowable_format(format_from_name(fx->format)) ? layout_pages(doc, 300, 450, 12, NULL) : 3;
    if (pages > 3) pages = 3;
    int any_ink = 0, all_ok = 1;
    for (int32_t page = 0; page < pages; page++) {
      float pw = 0, ph = 0;
      if (lr_page_size(doc, page, &pw, &ph) != LR_OK) break; /* fewer pages than 3 */
      float scale = 200.0f / pw;
      int32_t w = (int32_t)(pw * scale), h = (int32_t)(ph * scale);
      if (h > 2000) h = 2000;
      const posted* p = NULL;
      const unsigned char* px = render_sync(doc, tile(page, scale, 0, 0, w, h, 0, 0xFFFFFFFFu), 100 * i + page, &p);
      if (!px) {
        all_ok = 0;
        continue;
      }
      CHECK(p->w == w && p->h == h && p->stride == 4 * w && p->port == TEST_PORT);
      CHECK(p->thread != g_main_thread);
      int inked = 0, opaque = 1;
      for (int y = 0; y < h; y++)
        for (int x = 0; x < w; x++) {
          const unsigned char* q = pixel_at(px, (int)p->stride, x, y);
          if (q[3] != 255) opaque = 0;
          if (q[0] < 200 || q[1] < 200 || q[2] < 200) inked++;
        }
      printf("  %-28s page %d %dx%d scale %.3f inked %d\n", fx->file, (int)page, (int)w, (int)h, scale, inked);
      CHECK(opaque);
      if (inked) any_ink = 1;
      lr_free_pixels(p->addr);
    }
    CHECK(all_ok);
    if (!any_ink) fprintf(stderr, "  %s: the first pages are all blank\n", fx->file);
    CHECK(any_ink);
    if (all_ok && any_ink) rendered++;
    lr_doc_close(doc);
  }
  CHECK(rendered == LR_FIXTURE_COUNT - 2); /* all but corrupt.epub and password.pdf */
  check_no_malformed_posts();
  lr_shutdown();
  check_all_released();
}

/* A 200x200 pt page: a black 40x40 square at (50,110)-(90,150) and a red 2x2 image scaled to (120,40)-(160,80)
 * (top-left page coordinates). */
static const char* write_shapes_pdf(void) {
  static char path[1024];
  const char* pdf =
      "%PDF-1.4\n"
      "1 0 obj <</Type /Catalog /Pages 2 0 R>> endobj\n"
      "2 0 obj <</Type /Pages /Kids [3 0 R] /Count 1>> endobj\n"
      "3 0 obj <</Type /Page /Parent 2 0 R /MediaBox [0 0 200 200] /Contents 4 0 R"
      " /Resources <</XObject <</Im1 5 0 R>>>>>> endobj\n"
      "4 0 obj <</Length 60>> stream\n0 0 0 rg 50 50 40 40 re f q 40 0 0 40 120 120 cm /Im1 Do Q\nendstream endobj\n"
      "5 0 obj <</Type /XObject /Subtype /Image /Width 2 /Height 2 /ColorSpace /DeviceRGB /BitsPerComponent 8"
      " /Filter /ASCIIHexDecode /Length 25>> stream\nFF0000FF0000FF0000FF0000>\nendstream endobj\n"
      "trailer <</Root 1 0 R>>\n%%EOF\n";
  snprintf(path, sizeof path, "%s/shapes.pdf", LR_TEST_TMP_DIR);
  CHECK(write_file(path, pdf, strlen(pdf)));
  return path;
}

static void render_tile_pixels(void) {
  init_async(2);
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(write_shapes_pdf(), &doc), LR_OK);
  if (!doc) return;
  const posted* p = NULL;

  /* Whole page at scale 1 on white. */
  const unsigned char* full = render_sync(doc, tile(0, 1, 0, 0, 200, 200, 0, 0xFFFFFFFFu), 1, &p);
  CHECK(full != NULL);
  if (full) {
    CHECK(p->w == 200 && p->h == 200 && p->stride == 800);
    if (!rgba_near(pixel_at(full, 800, 70, 130), 0, 0, 0, 255, 8)) print_px("square", pixel_at(full, 800, 70, 130));
    CHECK(rgba_near(pixel_at(full, 800, 70, 130), 0, 0, 0, 255, 8));     /* inside the square */
    CHECK(rgba_near(pixel_at(full, 800, 10, 10), 255, 255, 255, 255, 0)); /* background */
    CHECK(rgba_near(pixel_at(full, 800, 70, 60), 255, 255, 255, 255, 0)); /* above the square: y is top-down */
    if (!rgba_near(pixel_at(full, 800, 140, 60), 255, 0, 0, 255, 8)) print_px("image", pixel_at(full, 800, 140, 60));
    CHECK(rgba_near(pixel_at(full, 800, 140, 60), 255, 0, 0, 255, 8));   /* the red image */
  }

  /* A tile at an offset holds exactly the same pixels as that region of the full page. */
  const posted* q = NULL;
  const unsigned char* part = render_sync(doc, tile(0, 1, 40, 100, 64, 48, 0, 0xFFFFFFFFu), 2, &q);
  CHECK(part != NULL);
  if (full && part) {
    CHECK(q->w == 64 && q->h == 48 && q->stride == 256);
    int same = 1;
    for (int y = 0; y < 48; y++)
      if (memcmp(pixel_at(part, 256, 0, y), pixel_at(full, 800, 40, 100 + y), 64 * 4) != 0) same = 0;
    CHECK(same);
  }

  /* Scale 2: the square moves to (100,220)-(180,300). */
  const unsigned char* big = render_sync(doc, tile(0, 2, 0, 0, 400, 400, 0, 0xFFFFFFFFu), 3, &p);
  CHECK(big != NULL);
  if (big) {
    CHECK(rgba_near(pixel_at(big, 1600, 140, 260), 0, 0, 0, 255, 8));
    CHECK(rgba_near(pixel_at(big, 1600, 70, 130), 255, 255, 255, 255, 0));
  }

  /* background_rgba is 0xRRGGBBAA; alpha 0 leaves the page transparent (premultiplied zeros). */
  const unsigned char* tinted = render_sync(doc, tile(0, 1, 0, 0, 200, 200, 0, 0x336699FFu), 4, &p);
  CHECK(tinted != NULL);
  if (tinted) {
    if (!rgba_near(pixel_at(tinted, 800, 10, 10), 0x33, 0x66, 0x99, 255, 0)) print_px("bg", pixel_at(tinted, 800, 10, 10));
    CHECK(rgba_near(pixel_at(tinted, 800, 10, 10), 0x33, 0x66, 0x99, 255, 0));
  }
  const unsigned char* clear = render_sync(doc, tile(0, 1, 0, 0, 200, 200, 0, 0), 5, &p);
  CHECK(clear != NULL);
  if (clear) {
    CHECK(rgba_near(pixel_at(clear, 800, 10, 10), 0, 0, 0, 0, 0));
    CHECK(rgba_near(pixel_at(clear, 800, 70, 130), 0, 0, 0, 255, 8));
  }

  /* A tile beyond the page edge renders background there. */
  const unsigned char* edge = render_sync(doc, tile(0, 1, 180, 180, 40, 40, 0, 0xFFFFFFFFu), 6, &p);
  CHECK(edge != NULL);
  if (edge) CHECK(rgba_near(pixel_at(edge, 160, 39, 39), 255, 255, 255, 255, 0));

  lr_test_lock();
  free_posted_pixels();
  lr_test_unlock();
  check_no_malformed_posts();
  lr_doc_close(doc);
  lr_shutdown();
  check_all_released();
}

/* Display lists are cached per page: a new layout must not render the old one's pages. */
static void relayout_invalidates_cached_pages(void) {
  init_async(1);
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("alice-in-wonderland.epub"), &doc), LR_OK);
  if (!doc) return;
  layout_pages(doc, 300, 450, 12, NULL);
  const posted *a = NULL, *b = NULL, *c = NULL;
  const unsigned char* small = render_sync(doc, tile(1, 1, 0, 0, 300, 450, 0, 0xFFFFFFFFu), 1, &a);
  const unsigned char* again = render_sync(doc, tile(1, 1, 0, 0, 300, 450, 0, 0xFFFFFFFFu), 2, &b);
  layout_pages(doc, 300, 450, 24, NULL);
  const unsigned char* large = render_sync(doc, tile(1, 1, 0, 0, 300, 450, 0, 0xFFFFFFFFu), 3, &c);
  CHECK(small && again && large);
  if (small && again && large) {
    CHECK(memcmp(small, again, 300 * 450 * 4) == 0); /* same layout: same pixels (from the cache) */
    CHECK(memcmp(small, large, 300 * 450 * 4) != 0); /* bigger font: different page */
  }
  lr_test_lock();
  free_posted_pixels();
  lr_test_unlock();
  lr_doc_close(doc);
  lr_shutdown();
  check_all_released();
}

/* invert_text inverts everything but image blocks, then lays the result over the (uninverted) background. */
static void invert_text_keeps_images(void) {
  init_async(2);
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(write_shapes_pdf(), &doc), LR_OK);
  if (!doc) return;
  const posted* p = NULL;
  const unsigned char* dark = render_sync(doc, tile(0, 1, 0, 0, 200, 200, 1, 0x101010FFu), 1, &p);
  CHECK(dark != NULL);
  if (dark) {
    if (!rgba_near(pixel_at(dark, 800, 70, 130), 255, 255, 255, 255, 8)) print_px("square", pixel_at(dark, 800, 70, 130));
    CHECK(rgba_near(pixel_at(dark, 800, 70, 130), 255, 255, 255, 255, 8)); /* black square -> white */
    CHECK(rgba_near(pixel_at(dark, 800, 10, 10), 0x10, 0x10, 0x10, 255, 0)); /* theme background as given */
    if (!rgba_near(pixel_at(dark, 800, 140, 60), 255, 0, 0, 255, 8)) print_px("image", pixel_at(dark, 800, 140, 60));
    CHECK(rgba_near(pixel_at(dark, 800, 140, 60), 255, 0, 0, 255, 8));   /* the image keeps its colours */
  }
  /* Same through a tile that only partly covers the image (image rects are mapped into tile space). */
  const unsigned char* part = render_sync(doc, tile(0, 1, 130, 30, 50, 50, 1, 0x101010FFu), 2, &p);
  CHECK(part != NULL);
  if (part) CHECK(rgba_near(pixel_at(part, 200, 10, 30), 255, 0, 0, 255, 8)); /* page (140,60) */
  lr_doc_close(doc);

  /* An image-only page is left alone; a text page changes. */
  const char* files[] = {"scanned.pdf", "text-outline.pdf"};
  for (int f = 0; f < 2; f++) {
    CHECK_STATUS(lr_doc_open(fixture(files[f]), &doc), LR_OK);
    if (!doc) continue;
    const posted *a = NULL, *b = NULL;
    const unsigned char* normal = render_sync(doc, tile(0, 0.5f, 0, 0, 200, 200, 0, 0xFFFFFFFFu), 10 + 2 * f, &a);
    const unsigned char* inverted = render_sync(doc, tile(0, 0.5f, 0, 0, 200, 200, 1, 0xFFFFFFFFu), 11 + 2 * f, &b);
    CHECK(normal && inverted);
    if (normal && inverted) {
      int differ = memcmp(normal, inverted, 200 * 200 * 4) != 0;
      printf("  %s: inverted differs = %d\n", files[f], differ);
      CHECK(differ == (f == 1));
    }
    lr_doc_close(doc);
  }
  lr_test_lock();
  free_posted_pixels();
  lr_test_unlock();
  check_no_malformed_posts();
  lr_shutdown();
  check_all_released();
}

/* One worker held inside the post of a blocker request: 100 requests queue up behind it and are cancelled. */
static void cancel_queued_requests(void) {
  init_async(1);
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_OK);
  if (!doc) return;
  lr_tile_request r = tile(0, 0.5f, 0, 0, 64, 64, 0, 0xFFFFFFFFu);
  close_gate(1000);
  CHECK_STATUS(lr_render_tile_async(doc, &r, 1000, TEST_PORT), LR_OK);
  CHECK(wait_gate_reached(30000));
  for (int64_t id = 1; id <= 100; id++) {
    r.page = (int32_t)(id % 3);
    CHECK_STATUS(lr_render_tile_async(doc, &r, id, TEST_PORT), LR_OK);
  }
  for (int64_t id = 1; id <= 100; id++) lr_cancel(id);
  lr_cancel(1000);  /* the blocker is already being posted: its outcome is final */
  lr_cancel(99999); /* unknown ids are ignored */
  open_gate();
  CHECK(wait_posts(101, 30000) == 101);
  lr_test_lock();
  int n = 0;
  const posted* b = post_for(1000, &n);
  CHECK(n == 1 && b && b->status == LR_OK && b->addr != 0);
  int all_cancelled = 1;
  for (int64_t id = 1; id <= 100; id++) {
    const posted* p = post_for(id, &n);
    if (n != 1 || !p || p->status != LR_E_CANCELLED || p->w || p->h || p->stride || p->addr) all_cancelled = 0;
  }
  CHECK(all_cancelled);
  free_posted_pixels();
  lr_test_unlock();
  lr_cancel(1); /* after completion: a no-op */
  lr_test_sleep_ms(50);
  CHECK(wait_posts(0, 0) == 101);
  check_no_malformed_posts();
  lr_doc_close(doc);
  lr_shutdown();
  check_all_released();
}

/* Holds the worker after it rasterised request g_held_id until the test releases it. */
static int64_t g_held_id = -1;
static int g_held_reached, g_held_release;

static void hold_after_render(int64_t id) {
  lr_test_lock();
  if (id == g_held_id) {
    g_held_reached = 1;
    lr_test_notify_all();
    while (!g_held_release) lr_test_wait(100);
  }
  lr_test_unlock();
}

/* A request cancelled while it renders (pixels already drawn) still reports LR_E_CANCELLED, and the pixels are
 * freed by libreader. */
static void cancel_running_request(void) {
  init_async(1);
  lr_test_lock();
  g_held_id = 7;
  g_held_reached = g_held_release = 0;
  lr_test_unlock();
  lr_test_set_rendered_hook(hold_after_render);
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_OK);
  if (!doc) return;
  lr_tile_request r = tile(0, 0.5f, 0, 0, 64, 64, 0, 0xFFFFFFFFu);
  CHECK_STATUS(lr_render_tile_async(doc, &r, 7, TEST_PORT), LR_OK);
  uint64_t end = lr_test_now_ms() + 30000;
  lr_test_lock();
  while (!g_held_reached && lr_test_now_ms() < end) lr_test_wait(50);
  int reached = g_held_reached;
  lr_test_unlock();
  CHECK(reached);
  CHECK(wait_posts(0, 0) == 0);
  lr_cancel(7);
  lr_test_lock();
  g_held_release = 1;
  lr_test_notify_all();
  lr_test_unlock();
  CHECK(wait_posts(1, 30000) == 1);
  lr_test_lock();
  int n = 0;
  const posted* p = post_for(7, &n);
  CHECK(n == 1 && p && p->status == LR_E_CANCELLED && p->addr == 0 && p->w == 0 && p->h == 0 && p->stride == 0);
  lr_test_unlock();
  lr_test_set_rendered_hook(NULL);
  check_no_malformed_posts();
  lr_doc_close(doc);
  lr_shutdown();
  check_all_released(); /* the drawn pixels were freed without lr_free_pixels */
}

/* Role 0 holds the document mutex (like a long layout or search) for up to 5 s, or until role 1 has queued a
 * render and cancelled an unknown id; role 1 must manage both while the mutex is held. */
static lr_doc* g_busy_doc;
static int g_busy_held, g_busy_enqueued, g_busy_enqueued_while_held;
static lr_status g_busy_status = LR_E_INTERNAL;

static void hold_doc_or_enqueue(void* arg) {
  if (*(int*)arg == 0) {
    lr_test_lock_doc(g_busy_doc);
    lr_test_lock();
    g_busy_held = 1;
    lr_test_notify_all();
    uint64_t end = lr_test_now_ms() + 5000;
    while (!g_busy_enqueued && lr_test_now_ms() < end) lr_test_wait(50);
    g_busy_enqueued_while_held = g_busy_enqueued;
    lr_test_unlock();
    lr_test_unlock_doc(g_busy_doc);
  } else {
    lr_test_lock();
    while (!g_busy_held) lr_test_wait(50);
    lr_test_unlock();
    lr_tile_request r = tile(0, 0.5f, 0, 0, 64, 64, 0, 0xFFFFFFFFu);
    lr_status st = lr_render_tile_async(g_busy_doc, &r, 31, TEST_PORT);
    lr_cancel(424242);
    lr_test_lock();
    g_busy_status = st;
    g_busy_enqueued = 1;
    lr_test_notify_all();
    lr_test_unlock();
  }
}

/* lr_render_tile_async runs on the UI isolate: it must not wait for work holding the document. */
static void render_tile_async_does_not_wait_for_document(void) {
  init_async(1);
  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &g_busy_doc), LR_OK);
  if (!g_busy_doc) return;
  g_busy_held = g_busy_enqueued = g_busy_enqueued_while_held = 0;
  int roles[2] = {0, 1};
  void* args[2] = {&roles[0], &roles[1]};
  CHECK(lr_test_run_parallel(2, hold_doc_or_enqueue, args) == 0);
  CHECK(g_busy_enqueued_while_held);
  CHECK_STATUS(g_busy_status, LR_OK);
  CHECK(wait_posts(1, 30000) == 1); /* the request renders once the document is free */
  lr_test_lock();
  int n = 0;
  const posted* p = post_for(31, &n);
  CHECK(n == 1 && p && p->status == LR_OK);
  free_posted_pixels();
  lr_test_unlock();
  check_no_malformed_posts();
  lr_doc_close(g_busy_doc);
  g_busy_doc = NULL;
  lr_shutdown();
  check_all_released();
}

/* Closing a document with renders still queued: they finish as cancelled and the last one frees the document. */
static void close_document_with_queued_renders(void) {
  init_async(1);
  lr_doc *a = NULL, *b = NULL;
  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &a), LR_OK);
  CHECK_STATUS(lr_doc_open(fixture("story.fb2"), &b), LR_OK);
  if (!a || !b) return;
  lay_out(b);
  lr_tile_request r = tile(0, 0.5f, 0, 0, 64, 64, 0, 0xFFFFFFFFu);
  close_gate(500);
  CHECK_STATUS(lr_render_tile_async(b, &r, 500, TEST_PORT), LR_OK);
  CHECK(wait_gate_reached(30000));
  for (int64_t id = 1; id <= 10; id++) CHECK_STATUS(lr_render_tile_async(a, &r, id, TEST_PORT), LR_OK);
  lr_doc_close(a);
  lr_test_counts c;
  lr_test_get_counts(&c);
  CHECK(c.docs == 2 && c.jobs == 11); /* `a` lives on in its queued jobs */
  open_gate();
  CHECK(wait_posts(11, 30000) == 11);
  lr_test_lock();
  int ok = 1, n = 0;
  for (int64_t id = 1; id <= 10; id++) {
    const posted* p = post_for(id, &n);
    if (n != 1 || !p || p->status != LR_E_CANCELLED || p->addr) ok = 0;
  }
  CHECK(ok);
  const posted* blocker = post_for(500, &n);
  CHECK(n == 1 && blocker && blocker->status == LR_OK);
  free_posted_pixels();
  lr_test_unlock();
  for (int i = 0; i < 100; i++) { /* the worker posts, then releases the document */
    lr_test_get_counts(&c);
    if (c.docs == 1 && c.jobs == 0) break;
    lr_test_sleep_ms(10);
  }
  CHECK(c.docs == 1 && c.jobs == 0);
  check_no_malformed_posts();
  lr_doc_close(b);
  lr_shutdown();
  check_all_released();
}

/* Waits until lr_shutdown has detached the pool, then gives it a moment to mark it stopping (it does so right
 * after detaching, without waiting for anything). */
static void wait_pool_detached(void) {
  uint64_t end = lr_test_now_ms() + 30000;
  while (lr_test_pool_attached() && lr_test_now_ms() < end) lr_test_sleep_ms(5);
  lr_test_sleep_ms(100);
}

/* role 0 shuts down (joining the worker held in the gate); role 1 opens the gate once shutdown has stopped the
 * pool, so the queued requests are never picked up by the worker. */
static void shutdown_or_open_gate(void* arg) {
  if (*(int*)arg == 0) {
    lr_shutdown();
  } else {
    wait_pool_detached();
    open_gate();
  }
}

/* role 0 shuts down while the worker is held after rasterising; role 1 releases it once the pool is stopping. */
static void shutdown_or_release_render(void* arg) {
  if (*(int*)arg == 0) {
    lr_shutdown();
  } else {
    wait_pool_detached();
    lr_test_lock();
    g_held_release = 1;
    lr_test_notify_all();
    lr_test_unlock();
  }
}

/* lr_shutdown while a render is running: it finishes as LR_E_CANCELLED and its pixels are freed. */
static void shutdown_cancels_running_render(void) {
  init_async(1);
  lr_test_lock();
  g_held_id = 9;
  g_held_reached = g_held_release = 0;
  lr_test_unlock();
  lr_test_set_rendered_hook(hold_after_render);
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_OK);
  if (!doc) return;
  lr_tile_request r = tile(0, 0.5f, 0, 0, 64, 64, 0, 0xFFFFFFFFu);
  CHECK_STATUS(lr_render_tile_async(doc, &r, 9, TEST_PORT), LR_OK);
  uint64_t end = lr_test_now_ms() + 30000;
  lr_test_lock();
  while (!g_held_reached && lr_test_now_ms() < end) lr_test_wait(50);
  int reached = g_held_reached;
  lr_test_unlock();
  CHECK(reached);
  int roles[2] = {0, 1};
  void* args[2] = {&roles[0], &roles[1]};
  CHECK(lr_test_run_parallel(2, shutdown_or_release_render, args) == 0);
  CHECK(wait_posts(1, 30000) == 1);
  lr_test_lock();
  int n = 0;
  const posted* p = post_for(9, &n);
  CHECK(n == 1 && p && p->status == LR_E_CANCELLED && p->addr == 0);
  lr_test_unlock();
  lr_test_set_rendered_hook(NULL);
  check_no_malformed_posts();
  lr_doc_close(doc);
  check_all_released();
}

/* More pages than the display-list cache holds: evicted pages are rebuilt and render the same pixels. */
static void page_cache_eviction(void) {
  init_async(1);
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("alice-in-wonderland.epub"), &doc), LR_OK);
  if (!doc) return;
  int32_t pages = layout_pages(doc, 300, 450, 12, NULL);
  CHECK(pages >= 12);
  const posted* p = NULL;
  const unsigned char* first = render_sync(doc, tile(1, 0.5f, 0, 0, 150, 225, 0, 0xFFFFFFFFu), 1, &p);
  for (int32_t page = 2; page < 12 && page < pages; page++)
    CHECK(render_sync(doc, tile(page, 0.5f, 0, 0, 150, 225, 0, 0xFFFFFFFFu), page, &p) != NULL);
  const unsigned char* again = render_sync(doc, tile(1, 0.5f, 0, 0, 150, 225, 0, 0xFFFFFFFFu), 100, &p);
  CHECK(first && again);
  if (first && again) CHECK(memcmp(first, again, 150 * 225 * 4) == 0);
  lr_test_lock();
  free_posted_pixels();
  lr_test_unlock();
  check_no_malformed_posts();
  lr_doc_close(doc);
  lr_shutdown();
  check_all_released();
}

/* lr_shutdown with renders queued: each is posted once, as cancelled; the async API then refuses requests. */
static void shutdown_cancels_pending_renders(void) {
  init_async(1);
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_OK);
  if (!doc) return;
  lr_tile_request r = tile(0, 0.5f, 0, 0, 64, 64, 0, 0xFFFFFFFFu);
  close_gate(77);
  CHECK_STATUS(lr_render_tile_async(doc, &r, 77, TEST_PORT), LR_OK);
  CHECK(wait_gate_reached(30000));
  for (int64_t id = 1; id <= 20; id++) CHECK_STATUS(lr_render_tile_async(doc, &r, id, TEST_PORT), LR_OK);
  int roles[2] = {0, 1};
  void* args[2] = {&roles[0], &roles[1]};
  CHECK(lr_test_run_parallel(2, shutdown_or_open_gate, args) == 0);
  CHECK(wait_posts(21, 30000) == 21);
  lr_test_lock();
  int ok = 1, n = 0;
  for (int64_t id = 1; id <= 20; id++) {
    const posted* p = post_for(id, &n);
    if (n != 1 || !p || p->status != LR_E_CANCELLED) ok = 0;
  }
  CHECK(ok);
  post_for(77, &n);
  CHECK(n == 1); /* the blocker was already being posted: once */
  free_posted_pixels();
  lr_test_unlock();
  int before = wait_posts(0, 0);
  CHECK_FAILS_WITH(lr_render_tile_async(doc, &r, 999, TEST_PORT), LR_E_ARG);
  lr_test_sleep_ms(20);
  CHECK(wait_posts(0, 0) == before);
  check_no_malformed_posts();
  lr_doc_close(doc);
  check_all_released();
}

static void render_tile_validates_arguments(void) {
  reset_posts();
  lr_test_set_post_hook(NULL);
  init_or_die(); /* no Dart API data and no hook: the async API is unavailable */
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_OK);
  if (!doc) return;
  lr_tile_request good = tile(0, 1, 0, 0, 32, 32, 0, 0xFFFFFFFFu);
  CHECK_FAILS_WITH(lr_render_tile_async(doc, &good, 1, TEST_PORT), LR_E_ARG);
  lr_test_set_post_hook(capture_post);

  CHECK_FAILS_WITH(lr_render_tile_async(NULL, &good, 1, TEST_PORT), LR_E_ARG);
  CHECK_FAILS_WITH(lr_render_tile_async(doc, NULL, 1, TEST_PORT), LR_E_ARG);
  lr_tile_request bad[] = {
    tile(0, 0, 0, 0, 32, 32, 0, 0),         tile(0, -1, 0, 0, 32, 32, 0, 0),
    tile(0, (float)NAN, 0, 0, 32, 32, 0, 0), tile(0, (float)INFINITY, 0, 0, 32, 32, 0, 0),
    tile(0, 1, 0, 0, 0, 32, 0, 0),           tile(0, 1, 0, 0, 32, -1, 0, 0),
    tile(0, 1, 0, 0, 8193, 32, 0, 0),        tile(0, 1, 2147483640, 0, 32, 32, 0, 0),
  };
  for (size_t i = 0; i < sizeof bad / sizeof bad[0]; i++)
    CHECK_FAILS_WITH(lr_render_tile_async(doc, &bad[i], 1, TEST_PORT), LR_E_ARG);
  lr_tile_request out_of_range[] = {tile(-1, 1, 0, 0, 32, 32, 0, 0), tile(3, 1, 0, 0, 32, 32, 0, 0)};
  for (size_t i = 0; i < 2; i++)
    CHECK_FAILS_WITH(lr_render_tile_async(doc, &out_of_range[i], 1, TEST_PORT), LR_E_RANGE);
  lr_test_sleep_ms(50);
  CHECK(wait_posts(0, 0) == 0); /* refused requests post nothing */

  const posted* p = NULL;
  CHECK(render_sync(doc, good, 2, &p) != NULL);
  lr_test_sleep_ms(50);
  CHECK(wait_posts(0, 0) == 1);
  lr_test_lock();
  free_posted_pixels();
  lr_test_unlock();
  lr_free_pixels(0); /* no-op */
  lr_cancel(12345);  /* unknown id: no-op */

  int32_t w = -1, h = -1, stride = -1;
  int64_t px = -1;
  CHECK_FAILS_WITH(lr_render_cover(NULL, 10, 10, &w, &h, &stride, &px), LR_E_ARG);
  CHECK_FAILS_WITH(lr_render_cover(doc, 0, 10, &w, &h, &stride, &px), LR_E_ARG);
  CHECK_FAILS_WITH(lr_render_cover(doc, 10, -1, &w, &h, &stride, &px), LR_E_ARG);
  CHECK(px == 0 && w == 0 && h == 0 && stride == 0);
  CHECK_FAILS_WITH(lr_render_cover(doc, 10, 10, NULL, &h, &stride, &px), LR_E_ARG);
  CHECK_FAILS_WITH(lr_render_cover(doc, 10, 10, &w, &h, &stride, NULL), LR_E_ARG);
  lr_shutdown();
  /* Documents outlive lr_shutdown, but there are no workers any more. */
  CHECK_FAILS_WITH(lr_render_tile_async(doc, &good, 3, TEST_PORT), LR_E_ARG);
  lr_test_sleep_ms(20);
  CHECK(wait_posts(0, 0) == 1);
  lr_doc_close(doc);
  check_no_malformed_posts();
  check_all_released();
}

/* If the result cannot be delivered (port closed), libreader frees the pixels itself. */
static void failed_post_frees_pixels(void) {
  init_async(2);
  lr_test_lock();
  g_post_accepts = 0;
  lr_test_unlock();
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_OK);
  if (!doc) return;
  lr_tile_request r = tile(0, 1, 0, 0, 100, 100, 0, 0xFFFFFFFFu);
  for (int64_t id = 1; id <= 5; id++) CHECK_STATUS(lr_render_tile_async(doc, &r, id, TEST_PORT), LR_OK);
  CHECK(wait_posts(5, 30000) == 5);
  lr_doc_close(doc);
  lr_shutdown();
  check_no_malformed_posts();
  check_all_released(); /* no lr_free_pixels was called */
}

static void render_cover_fits_the_box(void) {
  init_or_die();
  const char* files[] = {"pride-and-prejudice.epub", "text-outline.pdf", "comic.cbz", "scanned.pdf"};
  for (int f = 0; f < 4; f++) {
    lr_doc* doc = NULL;
    CHECK_STATUS(lr_doc_open(fixture(files[f]), &doc), LR_OK);
    if (!doc) continue;
    lay_out(doc);
    float pw = 0, ph = 0;
    CHECK_STATUS(lr_page_size(doc, 0, &pw, &ph), LR_OK);
    int32_t w = 0, h = 0, stride = 0;
    int64_t px = 0;
    CHECK_STATUS(lr_render_cover(doc, 120, 160, &w, &h, &stride, &px), LR_OK);
    printf("  %-28s page %.0fx%.0f -> cover %dx%d\n", files[f], pw, ph, (int)w, (int)h);
    CHECK(px != 0 && stride == 4 * w);
    CHECK(w >= 1 && w <= 120 && h >= 1 && h <= 160);
    CHECK(w == 120 || h == 160); /* fills the box in one direction */
    CHECK(fabsf((float)w / (float)h - pw / ph) < 0.03f * (pw / ph) + 1.0f / (float)h);
    if (px) {
      int opaque = 1, inked = 0;
      const unsigned char* p = (const unsigned char*)(intptr_t)px;
      for (int i = 0; i < w * h; i++) {
        if (p[4 * i + 3] != 255) opaque = 0;
        if (p[4 * i] < 200) inked++;
      }
      CHECK(opaque);
      /* The Gutenberg EPUB's page 0 is blank in MuPDF's layout (its content starts on page 1): the cover is the
       * first page that is not blank. */
      CHECK(inked > 0);
    }
    lr_free_pixels(px);
    lr_doc_close(doc);
  }
  lr_shutdown();
  check_all_released();
}

/* Proposal 317: a reflowable document opens without a layout; the calls that work straight after open lay it out. */
static void open_does_not_layout_reflowable(void) {
  init_or_die();
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("pride-and-prejudice.epub"), &doc), LR_OK);
  if (!doc) return;
  lr_doc_info info;
  CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
  CHECK(info.reflowable == 1 && info.page_count == 0 && info.chapter_count == 0 && info.has_text_layer == 1);
  lr_free_doc_info(&info);
  lr_location loc = {0, 0};
  int32_t page = -1;
  float pw, ph;
  CHECK_FAILS_WITH(lr_location_to_page(doc, loc, &page), LR_E_RANGE);
  CHECK_FAILS_WITH(lr_page_to_location(doc, 0, &loc), LR_E_RANGE);
  CHECK_FAILS_WITH(lr_page_size(doc, 0, &pw, &ph), LR_E_RANGE);
  CHECK(layout_pages(doc, 400, 600, 12, NULL) > 1);
  CHECK_STATUS(lr_location_to_page(doc, loc, &page), LR_OK);
  CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
  CHECK(info.page_count > 1 && info.chapter_count > 1 && info.has_text_layer == 1);
  lr_free_doc_info(&info);
  lr_doc_close(doc);
  lr_shutdown();
}

static void on_demand_layout_serves_cover_text_search_outline(void) {
  init_or_die();
  const char* epubs[] = {"pride-and-prejudice.epub", "alice-in-wonderland.epub"};
  for (int i = 0; i < 2; i++) {
    lr_doc* doc = NULL;
    CHECK_STATUS(lr_doc_open(fixture(epubs[i]), &doc), LR_OK);
    if (!doc) continue;
    int32_t w = 0, h = 0, stride = 0;
    int64_t px = 0;
    CHECK_STATUS(lr_render_cover(doc, 400, 600, &w, &h, &stride, &px), LR_OK);
    CHECK(w > 0 && h > 0 && px != 0);
    CHECK(w * 3 >= h * 2 - 3 && w * 3 <= h * 2 + 3); /* the default layout is 2:3 */
    lr_free_pixels(px);
    lr_doc_info info;
    CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
    CHECK(info.page_count > 0 && info.chapter_count > 0); /* the cover laid it out */
    lr_free_doc_info(&info);
    lr_doc_close(doc);
  }
  /* Chapter text, search and outline on a document nobody laid out. */
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("alice-in-wonderland.epub"), &doc), LR_OK);
  if (doc) {
    int32_t len = 0;
    CHECK_STATUS(lr_chapter_length(doc, 0, &len), LR_OK);
    lr_hits hits;
    CHECK_STATUS(lr_search(doc, "Alice", 5, &hits), LR_OK);
    CHECK(hits.count > 0);
    lr_free_hits(&hits);
    lr_doc_close(doc);
  }
  lr_shutdown();
}

/* ---------- render stress ---------- */
typedef struct {
  int id;
  lr_doc* shared;
  int accepted;
  int64_t first_id;
  int failures;
  char first_error[256];
} client;

static void client_fail(client* c, const char* what, lr_status st) {
  if (c->failures++ == 0)
    snprintf(c->first_error, sizeof c->first_error, "%s -> %d (%s)", what, (int)st, lr_last_error());
}

static unsigned int next_rand(unsigned int* seed) {
  *seed = *seed * 1103515245u + 12345u;
  return *seed >> 16;
}

/* Renders, cancels, re-layouts and closes-while-queued on its own document and on one shared by all clients. */
static void stress_client(void* arg) {
  static const char* files[] = {"text-outline.pdf", "story.fb2",        "comic.cbz",
                                "alice-in-wonderland.mobi", "scanned.pdf", "pride-and-prejudice.epub"};
  client* c = (client*)arg;
  unsigned int seed = 777u + 31u * (unsigned int)c->id;
  char path[1024];
  int file = c->id % 6;
  snprintf(path, sizeof path, "%s/%s", LR_FIXTURES_DIR, files[file]);
  lr_doc* own = NULL;
  lr_status st = lr_doc_open(path, &own);
  if (st != LR_OK) {
    client_fail(c, "open", st);
    return;
  }
  lay_out(own);
  for (int it = 0; it < 60; it++) {
    int use_shared = next_rand(&seed) % 3 == 0;
    lr_doc* doc = use_shared ? c->shared : own;
    lr_doc_info info;
    st = lr_doc_info_get(doc, &info);
    if (st != LR_OK) {
      client_fail(c, "info", st);
      continue;
    }
    int32_t pages = info.page_count;
    lr_free_doc_info(&info);
    int32_t size = 48 + (int32_t)(next_rand(&seed) % 160);
    lr_tile_request r = tile((int32_t)(next_rand(&seed) % (unsigned)pages), 0.25f + (next_rand(&seed) % 8) * 0.25f,
                             (int32_t)(next_rand(&seed) % 200), (int32_t)(next_rand(&seed) % 300), size, size,
                             (int)(next_rand(&seed) % 2), 0xFFFFFFFFu);
    int64_t id = c->first_id + c->accepted;
    st = lr_render_tile_async(doc, &r, id, TEST_PORT);
    if (st == LR_OK) c->accepted++;
    else if (!(use_shared && st == LR_E_RANGE)) client_fail(c, "render_tile_async", st); /* shared: re-layout race */

    if (it % 5 == 4 && c->accepted > 0) lr_cancel(c->first_id + (int64_t)(next_rand(&seed) % (unsigned)c->accepted));
    if (it % 11 == 10) {
      lr_layout_params lp = {(float)(250 + next_rand(&seed) % 200), (float)(350 + next_rand(&seed) % 200),
                             (float)(9 + next_rand(&seed) % 8), NULL};
      int32_t n = 0;
      st = lr_layout(next_rand(&seed) % 2 ? c->shared : own, &lp, &n);
      if (st != LR_OK) client_fail(c, "layout", st);
    }
    if (it % 17 == 16) { /* close with renders queued, then reopen (another file) */
      lr_doc_close(own);
      file = (file + 1) % 6;
      snprintf(path, sizeof path, "%s/%s", LR_FIXTURES_DIR, files[file]);
      own = NULL;
      st = lr_doc_open(path, &own);
      if (st != LR_OK) {
        client_fail(c, "reopen", st);
        return;
      }
      lay_out(own);
    }
  }
  lr_doc_close(own);
}

static void render_stress_threads(void) {
  int64_t first_round_harfbuzz = -1;
  for (int round = 0; round < 3; round++) {
    init_async(4);
    lr_doc* shared = NULL;
    CHECK_STATUS(lr_doc_open(fixture("alice-in-wonderland.epub"), &shared), LR_OK);
    if (!shared) return;
    lay_out(shared);
    client clients[4];
    void* args[4];
    for (int i = 0; i < 4; i++) {
      memset(&clients[i], 0, sizeof clients[i]);
      clients[i].id = i + 4 * round;
      clients[i].shared = shared;
      clients[i].first_id = (int64_t)(i + 1) * 1000000;
      args[i] = &clients[i];
    }
    CHECK(lr_test_run_parallel(4, stress_client, args) == 0);
    int total = 0;
    for (int i = 0; i < 4; i++) {
      if (clients[i].failures)
        fprintf(stderr, "  client %d: %d failures, first: %s\n", i, clients[i].failures, clients[i].first_error);
      CHECK(clients[i].failures == 0);
      total += clients[i].accepted;
    }
    CHECK(wait_posts(total, 120000) == total);
    lr_test_sleep_ms(50);
    lr_test_lock();
    CHECK(g_posted_count == total); /* exactly one post per accepted request */
    int ok = 0, cancelled = 0, range = 0, other = 0, missing = 0;
    for (int i = 0; i < 4; i++)
      for (int k = 0; k < clients[i].accepted; k++) {
        int n = 0;
        const posted* p = post_for(clients[i].first_id + k, &n);
        if (n != 1 || !p) {
          missing++;
          continue;
        }
        if (p->status == LR_OK && p->addr && p->w > 0 && p->stride == 4 * p->w) ok++;
        else if (p->status == LR_E_CANCELLED && !p->addr) cancelled++;
        else if (p->status == LR_E_RANGE && !p->addr) range++;
        else other++;
      }
    printf("  round %d: %d requests -> ok %d, cancelled %d, range %d, other %d, missing/duplicate %d\n", round,
           total, ok, cancelled, range, other, missing);
    CHECK(missing == 0 && other == 0);
    CHECK(ok > 0 && cancelled > 0);
    free_posted_pixels();
    lr_test_unlock();
    check_no_malformed_posts();
    lr_doc_close(shared);
    lr_shutdown();
    int64_t harfbuzz = check_all_released();
    if (round == 0) first_round_harfbuzz = harfbuzz;
    else CHECK(harfbuzz == first_round_harfbuzz); /* HarfBuzz's statics do not grow with more work */
  }
}

/* ---------- text ---------- */

/* UTF-8 -> UTF-16 (test helper; input is trusted to be valid UTF-8). Returns a malloc'd array, *out_len units. */
static uint16_t* utf16_of(const char* s, int* out_len) {
  size_t n = strlen(s);
  uint16_t* out = (uint16_t*)malloc((n + 1) * sizeof *out);
  int len = 0;
  const unsigned char* p = (const unsigned char*)s;
  while (*p) {
    uint32_t c;
    if (*p < 0x80) c = *p++;
    else if ((*p & 0xE0) == 0xC0) { c = (uint32_t)(*p++ & 0x1F) << 6; c |= *p++ & 0x3F; }
    else if ((*p & 0xF0) == 0xE0) { c = (uint32_t)(*p++ & 0x0F) << 12; c |= (uint32_t)(*p++ & 0x3F) << 6; c |= *p++ & 0x3F; }
    else {
      c = (uint32_t)(*p++ & 0x07) << 18; c |= (uint32_t)(*p++ & 0x3F) << 12;
      c |= (uint32_t)(*p++ & 0x3F) << 6; c |= *p++ & 0x3F;
    }
    if (c >= 0x10000) {
      c -= 0x10000;
      out[len++] = (uint16_t)(0xD800 + (c >> 10));
      out[len++] = (uint16_t)(0xDC00 + (c & 0x3FF));
    } else {
      out[len++] = (uint16_t)c;
    }
  }
  *out_len = len;
  return out;
}

/* The whole text of `chapter` via lr_chapter_length + lr_chapter_text_range, as UTF-16. NULL on failure. */
static uint16_t* chapter_text16(lr_doc* doc, int32_t chapter, int* out_len) {
  int32_t len = -1;
  char* utf8 = NULL;
  *out_len = 0;
  CHECK_STATUS(lr_chapter_length(doc, chapter, &len), LR_OK);
  if (len < 0) return NULL;
  CHECK_STATUS(lr_chapter_text_range(doc, chapter, 0, len, &utf8), LR_OK);
  if (!utf8) return NULL;
  uint16_t* text = utf16_of(utf8, out_len);
  lr_free_string(utf8);
  if (*out_len != len) {
    fprintf(stderr, "  chapter %d: lr_chapter_length %d but its text has %d UTF-16 units\n", (int)chapter, (int)len,
            *out_len);
    g_failures++;
  }
  return text;
}

static int box_is_finite(const lr_glyph* g) {
  return isfinite(g->x0) && isfinite(g->y0) && isfinite(g->x1) && isfinite(g->y1) && g->x0 <= g->x1 &&
         g->y0 <= g->y1;
}

/* Spells `chapter` from the page glyphs of the current layout, checking that every glyph belongs to the chapter
 * and that offsets run 0, 1, 2, ... without gaps. Returns a malloc'd UTF-16 array (never NULL), *out_len units;
 * *out_content counts the glyphs with a non-empty box (drawn characters, not separators). */
static uint16_t* spell_chapter(lr_doc* doc, int32_t chapter, int* out_len, int* out_content) {
  int cap = 1024, len = 0, content = 0;
  uint16_t* units = (uint16_t*)malloc((size_t)cap * sizeof *units);
  lr_location loc = {chapter, 0};
  int32_t page = -1;
  if (lr_location_to_page(doc, loc, &page) == LR_OK) {
    for (;; page++) {
      lr_location at;
      if (lr_page_to_location(doc, page, &at) != LR_OK || at.chapter != chapter) break;
      lr_page_text text;
      lr_status st = lr_page_text_get(doc, page, &text);
      if (st != LR_OK) {
        fprintf(stderr, "  lr_page_text_get(page %d) = %d: %s\n", (int)page, (int)st, lr_last_error());
        g_failures++;
        break;
      }
      for (int32_t i = 0; i < text.count; i++) {
        const lr_glyph* g = &text.glyphs[i];
        if (g->chapter != chapter || g->offset != len || !box_is_finite(g)) {
          fprintf(stderr, "  page %d glyph %d: chapter %d offset %d, want chapter %d offset %d (box %g,%g,%g,%g)\n",
                  (int)page, (int)i, (int)g->chapter, (int)g->offset, (int)chapter, len, g->x0, g->y0, g->x1, g->y1);
          g_failures++;
          lr_free_page_text(&text);
          goto done;
        }
        if (len == cap) units = (uint16_t*)realloc(units, (size_t)(cap *= 2) * sizeof *units);
        units[len++] = g->ch;
        if (g->x1 > g->x0) content++;
      }
      lr_free_page_text(&text);
    }
  }
done:
  *out_len = len;
  if (out_content) *out_content = content;
  return units;
}

static void print_mismatch(const char* what, const uint16_t* a, int alen, const uint16_t* b, int blen) {
  int i = 0;
  while (i < alen && i < blen && a[i] == b[i]) i++;
  fprintf(stderr, "  %s: differ at unit %d (lengths %d, %d)\n    a: \"", what, i, alen, blen);
  for (int k = i < 30 ? 0 : i - 30; k < alen && k < i + 30; k++) fputc(a[k] < 0x80 ? a[k] : '?', stderr);
  fprintf(stderr, "\"\n    b: \"");
  for (int k = i < 30 ? 0 : i - 30; k < blen && k < i + 30; k++) fputc(b[k] < 0x80 ? b[k] : '?', stderr);
  fprintf(stderr, "\"\n");
}

/* Every chapter's page glyphs spell exactly its chapter text. Returns the number of drawn glyphs seen. */
static long check_pages_spell_chapters(lr_doc* doc, const char* name) {
  lr_doc_info info;
  long drawn = 0;
  CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
  for (int32_t c = 0; c < info.chapter_count; c++) {
    int tlen = 0, slen = 0, content = 0;
    uint16_t* text = chapter_text16(doc, c, &tlen);
    uint16_t* spelled = spell_chapter(doc, c, &slen, &content);
    drawn += content;
    if (!text || tlen != slen || memcmp(text, spelled, (size_t)slen * sizeof *text) != 0) {
      char what[256];
      snprintf(what, sizeof what, "%s chapter %d: page glyphs vs chapter text", name, (int)c);
      print_mismatch(what, spelled, slen, text ? text : spelled, text ? tlen : 0);
      g_failures++;
    }
    free(text);
    free(spelled);
  }
  lr_free_doc_info(&info);
  return drawn;
}

static void text_validates_arguments(void) {
  init_or_die();
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_OK);
  if (!doc) return;
  lr_page_text text;
  int32_t len = -1;
  char* s = (char*)"untouched";
  CHECK_FAILS_WITH(lr_page_text_get(NULL, 0, &text), LR_E_ARG);
  CHECK(text.count == 0 && text.glyphs == NULL && text.image_block_count == 0 && text.image_blocks == NULL);
  CHECK_FAILS_WITH(lr_page_text_get(doc, 0, NULL), LR_E_ARG);
  CHECK_FAILS_WITH(lr_page_text_get(doc, -1, &text), LR_E_RANGE);
  CHECK_FAILS_WITH(lr_page_text_get(doc, 3, &text), LR_E_RANGE);
  CHECK(text.count == 0 && text.glyphs == NULL);
  CHECK_FAILS_WITH(lr_chapter_length(NULL, 0, &len), LR_E_ARG);
  CHECK_FAILS_WITH(lr_chapter_length(doc, 0, NULL), LR_E_ARG);
  CHECK_FAILS_WITH(lr_chapter_length(doc, 3, &len), LR_E_RANGE);
  CHECK_FAILS_WITH(lr_chapter_length(doc, -1, &len), LR_E_RANGE);
  CHECK(len == -1);
  CHECK_STATUS(lr_chapter_length(doc, 0, &len), LR_OK);
  CHECK(len > 0);
  CHECK_FAILS_WITH(lr_chapter_text_range(NULL, 0, 0, 1, &s), LR_E_ARG);
  CHECK_FAILS_WITH(lr_chapter_text_range(doc, 0, 0, 1, NULL), LR_E_ARG);
  s = (char*)"untouched";
  CHECK_FAILS_WITH(lr_chapter_text_range(doc, 3, 0, 1, &s), LR_E_RANGE);
  CHECK(s == NULL); /* cleared on failure */
  CHECK_FAILS_WITH(lr_chapter_text_range(doc, 0, -1, 1, &s), LR_E_RANGE);
  CHECK_FAILS_WITH(lr_chapter_text_range(doc, 0, 2, 1, &s), LR_E_RANGE);
  CHECK_FAILS_WITH(lr_chapter_text_range(doc, 0, 0, len + 1, &s), LR_E_RANGE);
  CHECK_STATUS(lr_chapter_text_range(doc, 0, len, len, &s), LR_OK); /* empty range */
  CHECK(s != NULL && s[0] == '\0');
  lr_free_string(s);
  lr_free_string(NULL);
  lr_free_page_text(NULL);
  memset(&text, 0, sizeof text);
  lr_free_page_text(&text); /* an empty struct is fine */
  lr_doc_close(doc);
  lr_shutdown();
  check_all_released();
}

/* A PDF with two lines of known text and an image. */
static const char* write_text_pdf(void) {
  static char path[1024];
  const char* pdf =
      "%PDF-1.4\n"
      "1 0 obj <</Type /Catalog /Pages 2 0 R>> endobj\n"
      "2 0 obj <</Type /Pages /Kids [3 0 R] /Count 1>> endobj\n"
      "3 0 obj <</Type /Page /Parent 2 0 R /MediaBox [0 0 300 200] /Contents 4 0 R"
      " /Resources <</Font <</F1 6 0 R>> /XObject <</Im1 5 0 R>>>>>> endobj\n"
      "4 0 obj <</Length 120>> stream\n"
      "BT /F1 12 Tf 20 150 Td (Hello  World) Tj 0 -40 Td (Second line) Tj ET q 40 0 0 40 200 20 cm /Im1 Do Q\n"
      "endstream endobj\n"
      "5 0 obj <</Type /XObject /Subtype /Image /Width 2 /Height 2 /ColorSpace /DeviceRGB /BitsPerComponent 8"
      " /Filter /ASCIIHexDecode /Length 25>> stream\nFF0000FF0000FF0000FF0000>\nendstream endobj\n"
      "6 0 obj <</Type /Font /Subtype /Type1 /BaseFont /Helvetica>> endobj\n"
      "trailer <</Root 1 0 R>>\n%%EOF\n";
  snprintf(path, sizeof path, "%s/text.pdf", LR_TEST_TMP_DIR);
  CHECK(write_file(path, pdf, strlen(pdf)));
  return path;
}

static void check_chapter_text(lr_doc* doc, int32_t chapter, const char* want) {
  int32_t len = -1;
  char* s = NULL;
  int want16 = 0;
  free(utf16_of(want, &want16));
  CHECK_STATUS(lr_chapter_length(doc, chapter, &len), LR_OK);
  CHECK_STATUS(lr_chapter_text_range(doc, chapter, 0, len, &s), LR_OK);
  if (!s || strcmp(s, want) != 0 || len != want16) {
    fprintf(stderr, "  chapter %d text \"%s\" (length %d), want \"%s\" (length %d)\n", (int)chapter, s ? s : "(null)",
            (int)len, want, want16);
    g_failures++;
  }
  lr_free_string(s);
}

/* Fixed layout: chapter == page; whitespace runs collapse to one space, lines are separated by '\n'. */
static void page_text_of_a_pdf(void) {
  init_or_die();
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(write_text_pdf(), &doc), LR_OK);
  if (!doc) return;
  check_chapter_text(doc, 0, "Hello World\nSecond line");
  lr_page_text text;
  CHECK_STATUS(lr_page_text_get(doc, 0, &text), LR_OK);
  CHECK(text.count == 23);
  if (text.count == 23) {
    const lr_glyph* h = &text.glyphs[0];
    CHECK(h->ch == 'H' && h->chapter == 0 && h->offset == 0);
    /* Page points, y down: the first line's baseline is at 200 - 150 = 50. */
    CHECK(h->x0 >= 19 && h->x0 <= 21 && h->x1 > h->x0 && h->y0 < 50 && h->y1 >= 48 && h->y1 <= 54);
    const lr_glyph* sep = &text.glyphs[11];
    const lr_glyph* s = &text.glyphs[12];
    CHECK(sep->ch == '\n' && sep->offset == 11 && s->ch == 'S' && s->offset == 12);
    CHECK(sep->x0 == sep->x1 && sep->x0 == s->x0 && sep->y0 == s->y0 && sep->y1 == s->y1); /* empty box */
    CHECK(s->y0 > h->y1 - 2);
  }
  CHECK(text.image_block_count == 1);
  if (text.image_block_count == 1) {
    const float* r = text.image_blocks; /* PDF 200..240 x 20..60 -> y down 140..180 */
    CHECK(fabsf(r[0] - 200) < 1 && fabsf(r[1] - 140) < 1 && fabsf(r[2] - 240) < 1 && fabsf(r[3] - 180) < 1);
  }
  lr_free_page_text(&text);
  CHECK(text.count == 0 && text.glyphs == NULL && text.image_block_count == 0 && text.image_blocks == NULL);
  lr_free_page_text(&text); /* twice is safe */

  char* s = NULL;
  CHECK_STATUS(lr_chapter_text_range(doc, 0, 6, 11, &s), LR_OK);
  CHECK(s && strcmp(s, "World") == 0);
  lr_free_string(s);
  lr_doc_close(doc);

  /* Image-only pages: no glyphs, but the image blocks. */
  CHECK_STATUS(lr_doc_open(fixture("scanned.pdf"), &doc), LR_OK);
  if (doc) {
    CHECK_STATUS(lr_page_text_get(doc, 0, &text), LR_OK);
    CHECK(text.count == 0 && text.image_block_count >= 1);
    lr_free_page_text(&text);
    int32_t len = -1;
    CHECK_STATUS(lr_chapter_length(doc, 0, &len), LR_OK);
    CHECK(len == 0);
    lr_doc_close(doc);
  }
  lr_shutdown();
  check_all_released();
}

static const char* write_fb2(const char* name, const char* body_xml) {
  static char path[1024];
  char xml[4096];
  snprintf(xml, sizeof xml,
           "<?xml version=\"1.0\" encoding=\"utf-8\"?>\n"
           "<FictionBook xmlns=\"http://www.gribuser.ru/xml/fictionbook/2.0\">"
           "<description><title-info><book-title>T</book-title></title-info></description>"
           "<body><section>%s</section></body></FictionBook>\n",
           body_xml);
  snprintf(path, sizeof path, "%s/%s", LR_TEST_TMP_DIR, name);
  CHECK(write_file(path, xml, strlen(xml)));
  return path;
}

/* Reflowable: the same chapter text whether lines wrap at spaces, after hyphens, at soft hyphens or not at all. */
static void reflowable_text_ignores_line_breaks(void) {
  init_or_die();
  lr_doc* doc = NULL;
  /* U+00AD soft hyphen, U+00E9 é, U+1D11E (outside the BMP: a surrogate pair in UTF-16). */
  const char* path = write_fb2("wraps.fb2",
                               "<p>Alpha beta   gamma.</p><p>A well-known soft\xC2\xADhyphenated caf\xC3\xA9"
                               " clef \xF0\x9D\x84\x9E sign and so on until the line has to wrap.</p>");
  CHECK_STATUS(lr_doc_open(path, &doc), LR_OK);
  if (!doc) return;
  const char* want = "Alpha beta gamma.\nA well-known softhyphenated caf\xC3\xA9 clef \xF0\x9D\x84\x9E sign and so "
                     "on until the line has to wrap.";
  float widths[] = {1000, 300, 90, 60, 40};
  for (size_t i = 0; i < sizeof widths / sizeof widths[0]; i++) {
    int32_t pages = layout_pages(doc, widths[i], i == 4 ? 80 : 400, 12, NULL);
    lr_doc_info info;
    CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
    printf("  width %g: %d pages, %d chapters\n", widths[i], (int)pages, (int)info.chapter_count);
    for (int32_t c = 0; c < info.chapter_count; c++) {
      int32_t len = -1;
      CHECK_STATUS(lr_chapter_length(doc, c, &len), LR_OK);
      if (len > 0) check_chapter_text(doc, c, want); /* FB2 may add an empty title chapter */
    }
    lr_free_doc_info(&info);
    CHECK(check_pages_spell_chapters(doc, "wraps.fb2") > 0);
  }
  lr_doc_close(doc);
  lr_shutdown();
  check_all_released();
}

/* Expects every page of `chapter` (which has text) to fail lr_page_text_get with LR_E_INTERNAL and, on at least one
 * page, a message containing `why` (which check fired). Returns the pages. */
static int expect_chapter_pages_fail(lr_doc* doc, int32_t chapter, const char* why) {
  int saw_why = 0;
  int32_t len = -1;
  CHECK_STATUS(lr_chapter_length(doc, chapter, &len), LR_OK); /* chapter text does not depend on the layout */
  CHECK(len > 0);
  lr_location loc = {chapter, 0};
  int32_t page = -1;
  int failed = 0;
  CHECK_STATUS(lr_location_to_page(doc, loc, &page), LR_OK);
  for (lr_location at; page >= 0 && lr_page_to_location(doc, page, &at) == LR_OK && at.chapter == chapter; page++) {
    lr_page_text pt;
    CHECK_FAILS_WITH(lr_page_text_get(doc, page, &pt), LR_E_INTERNAL);
    CHECK(pt.count == 0 && pt.glyphs == NULL && pt.image_block_count == 0 && pt.image_blocks == NULL);
    if (lr_last_error() && strstr(lr_last_error(), why)) saw_why = 1;
    failed++;
  }
  if (failed && !saw_why) {
    fprintf(stderr, "  chapter %d: no page failed with \"%s\" (last: \"%s\")\n", (int)chapter, why,
            lr_last_error() ? lr_last_error() : "(null)");
    g_failures++;
  }
  return failed;
}

/* The checks that make chapter_text_is_stable_across_layouts meaningful (glyph characters are copied from the chapter
 * text): when a layout draws other characters than the chapter text — user CSS that hides content, or that changes
 * it without changing how many characters there are — lr_page_text_get fails instead of returning wrong offsets.
 * (This MuPDF build opens no XHTML and ignores text-transform, hence FB2 and a list marker.)
 * A later layout without that CSS works again. */
static void page_text_rejects_layouts_that_change_content(void) {
  init_or_die();
  /* Fewer characters: the per-chapter count check. */
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(write_fb2("hidden.fb2", "<p>First paragraph.</p><p>Second paragraph.</p>"), &doc), LR_OK);
  if (doc) {
    layout_pages(doc, 400, 600, 12, "p { display: none; }");
    lr_doc_info info;
    CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
    int failed = 0;
    for (int32_t c = 0; c < info.chapter_count; c++) {
      int32_t len = -1;
      CHECK_STATUS(lr_chapter_length(doc, c, &len), LR_OK);
      if (len > 0) failed += expect_chapter_pages_fail(doc, c, "its pages show");
    }
    lr_free_doc_info(&info);
    CHECK(failed > 0);
    layout_pages(doc, 400, 600, 12, NULL);
    CHECK(check_pages_spell_chapters(doc, "hidden.fb2") > 0);
    lr_doc_close(doc);
  }

  /* Same number of characters, different ones: "Zq" hidden, a list marker "A." drawn instead. The per-character
   * check. */
  doc = NULL;
  CHECK_STATUS(lr_doc_open(write_fb2("marker.fb2", "<p><emphasis>Zq</emphasis>Only item</p>"), &doc), LR_OK);
  if (doc) {
    layout_pages(doc, 400, 600, 12, NULL);
    CHECK(check_pages_spell_chapters(doc, "marker.fb2") > 0);
    layout_pages(doc, 400, 600, 12,
                 "emphasis { display: none; } p { display: list-item; list-style-type: upper-alpha; "
                 "list-style-position: inside; }");
    lr_doc_info info;
    CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
    int failed = 0;
    for (int32_t c = 0; c < info.chapter_count; c++) {
      int32_t len = -1;
      CHECK_STATUS(lr_chapter_length(doc, c, &len), LR_OK);
      if (len > 0) failed += expect_chapter_pages_fail(doc, c, "in its text");
    }
    lr_free_doc_info(&info);
    CHECK(failed > 0);
    layout_pages(doc, 400, 600, 12, NULL);
    CHECK(check_pages_spell_chapters(doc, "marker.fb2") > 0);
    lr_doc_close(doc);
  }
  lr_shutdown();
  check_all_released();
}

/* Every fixture with text: page glyphs spell the chapter text, in two layouts for reflowable ones. */
static void page_text_spells_chapter_text(void) {
  init_or_die();
  for (int i = 0; i < LR_FIXTURE_COUNT; i++) {
    const lr_fixture* fx = &lr_fixtures[i];
    if (strcmp(fx->expect_open, "error") == 0 || fx->password) continue;
    lr_doc* doc = NULL;
    CHECK_STATUS(lr_doc_open(fixture(fx->file), &doc), LR_OK);
    if (!doc) continue;
    lr_doc_info info;
    CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
    int reflowable = info.reflowable, has_text = info.has_text_layer;
    lr_free_doc_info(&info);
    for (int pass = 0; pass < (reflowable ? 2 : 1); pass++) {
      if (reflowable) layout_pages(doc, pass ? 300 : 500, pass ? 450 : 700, pass ? 19 : 13, NULL);
      long drawn = check_pages_spell_chapters(doc, fx->file);
      printf("  %-28s pass %d: %ld glyphs\n", fx->file, pass, drawn);
      CHECK((drawn > 0) == (has_text != 0));
    }
    lr_doc_close(doc);
  }
  lr_shutdown();
  check_all_released();
}

/* A sampled glyph: where layout A put it, and what it is. */
typedef struct { int32_t chapter, offset; uint16_t ch; } sample;

/* F-ENG-06: the long EPUB's chapter text, built from its pages, is identical at 12 pt and at 22 pt (and in a third,
 * narrower layout with user CSS); 100 sampled drawn glyphs keep their chapter, offset and character.
 * Glyph characters are copied from the chapter text, so the string comparison here cannot fail on content by
 * itself: what makes it meaningful is that lr_page_text_get FAILS (and this test with it) unless every page's drawn
 * characters match the chapter text one by one — the count check in chapter_page_starts and the count and
 * per-character checks in lr_page_text_get (lr_text.c). Keep those checks. The hand-written expected text in
 * reflowable_text_ignores_line_breaks is the independent check of the separators. */
static void chapter_text_is_stable_across_layouts(void) {
  init_or_die();
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("pride-and-prejudice.epub"), &doc), LR_OK);
  if (!doc) return;
  lay_out(doc);
  lr_doc_info info;
  CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
  int32_t chapters = info.chapter_count;
  lr_free_doc_info(&info);

  struct { float w, h, font; const char* css; } layouts[] = {
    {400, 600, 12, NULL}, {400, 600, 22, NULL}, {280, 520, 16, "body { margin: 0 1.5em; line-height: 1.7; }"},
  };
  enum { LAYOUTS = sizeof layouts / sizeof layouts[0], SAMPLES = 100 };
  uint16_t** text[LAYOUTS];
  int* len[LAYOUTS];
  int32_t pages[LAYOUTS];
  sample samples[SAMPLES];
  int sampled = 0;
  for (int l = 0; l < LAYOUTS; l++) {
    pages[l] = layout_pages(doc, layouts[l].w, layouts[l].h, layouts[l].font, layouts[l].css);
    text[l] = (uint16_t**)calloc((size_t)chapters, sizeof *text[l]);
    len[l] = (int*)calloc((size_t)chapters, sizeof *len[l]);
    for (int32_t c = 0; c < chapters; c++) text[l][c] = spell_chapter(doc, c, &len[l][c], NULL);

    if (l == 0) {
      /* Sample drawn glyphs spread over the book (not separators: those have empty boxes). */
      for (int s = 0; s < SAMPLES * 4 && sampled < SAMPLES; s++) {
        int32_t page = (int32_t)(((int64_t)s * 7919) % pages[0]);
        lr_page_text pt;
        if (lr_page_text_get(doc, page, &pt) != LR_OK) continue;
        if (pt.count > 0) {
          const lr_glyph* g = &pt.glyphs[(s * 104729) % pt.count];
          if (g->x1 > g->x0) samples[sampled++] = (sample){g->chapter, g->offset, g->ch};
        }
        lr_free_page_text(&pt);
      }
      CHECK(sampled == SAMPLES);
    } else {
      /* Every sample is a drawn glyph at the same chapter + offset in this layout too. */
      int found = 0;
      for (int s = 0; s < sampled; s++) {
        lr_location loc = {samples[s].chapter, 0};
        int32_t page = -1;
        int hit = 0;
        CHECK_STATUS(lr_location_to_page(doc, loc, &page), LR_OK);
        for (; page >= 0 && page < pages[l] && !hit; page++) {
          lr_location at;
          if (lr_page_to_location(doc, page, &at) != LR_OK || at.chapter != samples[s].chapter) break;
          lr_page_text pt;
          if (lr_page_text_get(doc, page, &pt) != LR_OK) break;
          for (int32_t i = 0; i < pt.count; i++) {
            const lr_glyph* g = &pt.glyphs[i];
            if (g->offset == samples[s].offset) {
              hit = g->ch == samples[s].ch && g->x1 > g->x0;
              if (!hit) fprintf(stderr, "  layout %d: chapter %d offset %d is %u, was %u\n", l, (int)g->chapter,
                                (int)g->offset, g->ch, samples[s].ch);
              break;
            }
          }
          lr_free_page_text(&pt);
        }
        found += hit;
      }
      printf("  layout %d: %d/%d samples at the same chapter offset\n", l, found, sampled);
      CHECK(found == sampled);
    }
  }
  printf("  pages per layout: %d, %d, %d\n", (int)pages[0], (int)pages[1], (int)pages[2]);
  CHECK(pages[1] > pages[0]); /* the layouts really differ */

  long total = 0;
  for (int32_t c = 0; c < chapters; c++) {
    int tlen = 0;
    uint16_t* canonical = chapter_text16(doc, c, &tlen);
    total += tlen;
    for (int l = 0; l < LAYOUTS; l++) {
      if (!canonical || len[l][c] != tlen || memcmp(text[l][c], canonical, (size_t)tlen * sizeof *canonical) != 0) {
        char what[128];
        snprintf(what, sizeof what, "chapter %d, layout %d vs chapter text", (int)c, l);
        print_mismatch(what, text[l][c], len[l][c], canonical ? canonical : text[l][c], canonical ? tlen : 0);
        g_failures++;
      }
    }
    free(canonical);
  }
  printf("  %d chapters, %ld UTF-16 units of chapter text\n", (int)chapters, total);
  CHECK(total > 100000);
  for (int l = 0; l < LAYOUTS; l++) {
    for (int32_t c = 0; c < chapters; c++) free(text[l][c]);
    free(text[l]);
    free(len[l]);
  }
  lr_doc_close(doc);
  lr_shutdown();
  check_all_released();
}

/* ---------- outline & search ---------- */

static int ascii_lower(int c) { return c >= 'A' && c <= 'Z' ? c + 32 : c; }

/* 1 when a and b (or, with `prefix`, the start of a and b) are equal ignoring ASCII case and treating any whitespace
 * run as one space. */
static int loosely_match(const char* a, const char* b, int prefix) {
  for (;;) {
    int sa = 0, sb = 0;
    while (*a == ' ' || *a == '\n' || *a == '\t') a++, sa = 1;
    while (*b == ' ' || *b == '\n' || *b == '\t') b++, sb = 1;
    if (prefix && !*b) return 1;
    if (sa != sb && *a && *b) return 0;
    if (!*a || !*b) return !*a && !*b;
    if (ascii_lower((unsigned char)*a) != ascii_lower((unsigned char)*b)) return 0;
    a++, b++;
  }
}

static int loosely_equal(const char* a, const char* b) { return loosely_match(a, b, 0); }

/* The chapter text [start, end), malloc'd ("" on failure, which also fails the test). */
static char* text_range(lr_doc* doc, int32_t chapter, int32_t start, int32_t end) {
  char* s = NULL;
  CHECK_STATUS(lr_chapter_text_range(doc, chapter, start, end, &s), LR_OK);
  const char* from = s ? s : "";
  char* copy = (char*)malloc(strlen(from) + 1);
  if (copy) strcpy(copy, from);
  lr_free_string(s);
  return copy;
}

/* Up to `n` UTF-16 units of chapter text from `offset` (fewer at the chapter's end), malloc'd. */
static char* text_at(lr_doc* doc, int32_t chapter, int32_t offset, int32_t n) {
  int32_t len = 0;
  CHECK_STATUS(lr_chapter_length(doc, chapter, &len), LR_OK);
  return text_range(doc, chapter, offset, offset + n < len ? offset + n : len);
}

/* Checks every outline target is inside the book; returns the outline (caller frees). */
static lr_outline checked_outline(lr_doc* doc, const char* name) {
  lr_outline o;
  CHECK_STATUS(lr_outline_get(doc, &o), LR_OK);
  lr_doc_info info;
  CHECK_STATUS(lr_doc_info_get(doc, &info), LR_OK);
  for (int32_t i = 0; i < o.count; i++) {
    const lr_outline_item* it = &o.items[i];
    int32_t len = -1;
    int ok = it->title != NULL && it->level >= 0 && (i > 0 || it->level == 0) &&
             (i == 0 || it->level <= o.items[i - 1].level + 1) && it->chapter >= 0 &&
             it->chapter < info.chapter_count && lr_chapter_length(doc, it->chapter, &len) == LR_OK &&
             it->offset >= 0 && it->offset <= len;
    if (!ok) {
      fprintf(stderr, "  %s outline item %d: level %d \"%s\" -> chapter %d offset %d (length %d)\n", name, (int)i,
              (int)it->level, it->title ? it->title : "(null)", (int)it->chapter, (int)it->offset, (int)len);
      g_failures++;
    }
  }
  lr_free_doc_info(&info);
  return o;
}

/* Every entry of the EPUB fixtures' outlines lands on its heading: the text at the target starts like the title
 * ("CHAPTER XII." over "Chapter XII."). Prints every target, so a change in how targets are computed shows up. */
static void outline_targets_headings_in_epubs(void) {
  init_or_die();
  const char* files[] = {"pride-and-prejudice.epub", "alice-in-wonderland.epub"};
  for (int f = 0; f < 2; f++) {
    lr_doc* doc = NULL;
    CHECK_STATUS(lr_doc_open(fixture(files[f]), &doc), LR_OK);
    if (!doc) continue;
    lr_outline o = checked_outline(doc, files[f]);
    int headings = 0;
    for (int32_t i = 0; i < o.count; i++) {
      const lr_outline_item* it = &o.items[i];
      int32_t units = 0; /* the title's length in UTF-16 units (no astral characters in these titles) */
      for (const unsigned char* c = (const unsigned char*)it->title; *c; c++) units += (*c & 0xC0) != 0x80;
      char* at = text_at(doc, it->chapter, it->offset, units);
      int same = loosely_equal(at, it->title);
      headings += same;
      printf("  %s %d: \"%s\" -> %d:%d \"%s\"%s\n", files[f], (int)i, it->title, (int)it->chapter, (int)it->offset, at,
             same ? "" : " (differs)");
      free(at);
    }
    printf("  %s: %d of %d entries on their heading\n", files[f], headings, (int)o.count);
    CHECK(o.count > 10 && headings == o.count);
    lr_free_outline(&o);
    lr_doc_close(doc);
  }
  lr_shutdown();
  check_all_released();
}

static void outline_validates_arguments(void) {
  init_or_die();
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("text-outline.pdf"), &doc), LR_OK);
  if (!doc) return;
  lr_outline o = {7, (lr_outline_item*)&o};
  CHECK_FAILS_WITH(lr_outline_get(NULL, &o), LR_E_ARG);
  CHECK(o.count == 0 && o.items == NULL);
  CHECK_FAILS_WITH(lr_outline_get(doc, NULL), LR_E_ARG);
  lr_free_outline(NULL);
  lr_free_outline(&o); /* an empty struct is fine */
  lr_doc_close(doc);

  /* No outline: LR_OK and nothing to free. */
  const char* none[] = {"scanned.pdf", "comic.cbz"};
  for (int i = 0; i < 2; i++) {
    CHECK_STATUS(lr_doc_open(fixture(none[i]), &doc), LR_OK);
    if (!doc) continue;
    o.count = 7;
    CHECK_STATUS(lr_outline_get(doc, &o), LR_OK);
    CHECK(o.count == 0 && o.items == NULL);
    lr_free_outline(&o);
    lr_doc_close(doc);
  }
  lr_shutdown();
  check_all_released();
}

/* The fixtures' expected outlines (expected.json): titles in order, each targeting the text under its heading. */
static void outline_of_fixtures(void) {
  init_or_die();
  int checked = 0;
  for (int i = 0; i < LR_FIXTURE_COUNT; i++) {
    const lr_fixture* fx = &lr_fixtures[i];
    if (!fx->outline) continue;
    lr_doc* doc = NULL;
    CHECK_STATUS(lr_doc_open(fixture(fx->file), &doc), LR_OK);
    if (!doc) continue;
    lr_outline o = checked_outline(doc, fx->file);
    const char* want = fx->outline;
    int32_t n = 0;
    for (; *want && n < o.count; n++) {
      const char* nl = strchr(want, '\n');
      size_t wlen = nl ? (size_t)(nl - want) : strlen(want);
      const lr_outline_item* it = &o.items[n];
      char* at = text_at(doc, it->chapter, it->offset, (int32_t)wlen);
      printf("  %s: %d \"%s\" -> chapter %d offset %d: \"%s\"\n", fx->file, (int)it->level, it->title,
             (int)it->chapter, (int)it->offset, at);
      CHECK(strlen(it->title) == wlen && strncmp(it->title, want, wlen) == 0);
      CHECK(it->level == 0);
      CHECK(loosely_equal(at, it->title)); /* the heading's own text starts at the target */
      free(at);
      want = nl ? nl + 1 : want + wlen;
    }
    CHECK(*want == '\0' && n == o.count);
    lr_free_outline(&o);
    lr_doc_close(doc);
    checked++;
  }
  CHECK(checked > 0);
  lr_shutdown();
  check_all_released();
}

/* A fixed-layout destination's y is in the same space as the text boxes: write_text_pdf's page ("Hello World" at
 * PDF baseline 150, "Second line" at 110) with one entry whose /XYZ top (130) is between the lines targets the 'S'
 * of "Second" (offset 12). Ignoring y would give 0, a flipped y 23 (the chapter length). */
static void outline_of_a_pdf_targets_mid_page(void) {
  init_or_die();
  static char path[1024];
  const char* pdf =
      "%PDF-1.4\n"
      "1 0 obj <</Type /Catalog /Pages 2 0 R /Outlines 7 0 R>> endobj\n"
      "2 0 obj <</Type /Pages /Kids [3 0 R] /Count 1>> endobj\n"
      "3 0 obj <</Type /Page /Parent 2 0 R /MediaBox [0 0 300 200] /Contents 4 0 R"
      " /Resources <</Font <</F1 6 0 R>>>>>> endobj\n"
      "4 0 obj <</Length 80>> stream\n"
      "BT /F1 12 Tf 20 150 Td (Hello  World) Tj 0 -40 Td (Second line) Tj ET\n"
      "endstream endobj\n"
      "6 0 obj <</Type /Font /Subtype /Type1 /BaseFont /Helvetica>> endobj\n"
      "7 0 obj <</Type /Outlines /First 8 0 R /Last 8 0 R /Count 1>> endobj\n"
      "8 0 obj <</Title (Second) /Parent 7 0 R /Dest [3 0 R /XYZ 0 130 0]>> endobj\n"
      "trailer <</Root 1 0 R>>\n%%EOF\n";
  snprintf(path, sizeof path, "%s/outline.pdf", LR_TEST_TMP_DIR);
  CHECK(write_file(path, pdf, strlen(pdf)));
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(path, &doc), LR_OK);
  if (!doc) return;
  check_chapter_text(doc, 0, "Hello World\nSecond line");
  lr_outline o = checked_outline(doc, "outline.pdf");
  CHECK(o.count == 1);
  if (o.count == 1) {
    printf("  \"%s\" -> chapter %d offset %d\n", o.items[0].title, (int)o.items[0].chapter, (int)o.items[0].offset);
    CHECK(strcmp(o.items[0].title, "Second") == 0 && o.items[0].chapter == 0 && o.items[0].offset == 12);
  }
  lr_free_outline(&o);
  lr_doc_close(doc);
  lr_shutdown();
  check_all_released();
}

/* F-ENG-08: an EPUB's outline has entries, each targets text starting with its title's first word, and the targets
 * do not depend on the layout. */
static void outline_of_an_epub_is_stable_across_layouts(void) {
  init_or_die();
  const char* files[] = {"pride-and-prejudice.epub", "alice-in-wonderland.epub"};
  for (int f = 0; f < 2; f++) {
    lr_doc* doc = NULL;
    CHECK_STATUS(lr_doc_open(fixture(files[f]), &doc), LR_OK);
    if (!doc) continue;
    layout_pages(doc, 400, 600, 12, NULL);
    lr_outline a = checked_outline(doc, files[f]);
    layout_pages(doc, 280, 520, 22, "body { margin: 0 1.5em; line-height: 1.7; }");
    lr_outline b = checked_outline(doc, files[f]);
    CHECK(a.count > 3 && a.count == b.count);
    int same = 1, titled = 0, distinct = 0;
    for (int32_t i = 0; i < a.count && i < b.count; i++) {
      const lr_outline_item *x = &a.items[i], *y = &b.items[i];
      if (x->level != y->level || strcmp(x->title, y->title) != 0 || x->chapter != y->chapter ||
          x->offset != y->offset)
        same = 0;
      /* The text at the target starts with the title's first word (Gutenberg: "CHAPTER I." / "Chapter I."). */
      char word[64];
      int w = 0;
      for (const char* t = x->title; *t && *t != ' ' && w < 63; t++) word[w++] = *t;
      word[w] = '\0';
      char* at = text_at(doc, x->chapter, x->offset, w + 8);
      int starts = w > 0 && loosely_match(at, word, 1);
      if (starts) titled++;
      if (i < 4 || !starts)
        printf("  %s %d: %d \"%s\" -> %d:%d \"%s\"\n", files[f], (int)i, (int)x->level, x->title, (int)x->chapter,
               (int)x->offset, at);
      free(at);
      if (i > 0 && (x->chapter != a.items[i - 1].chapter || x->offset != a.items[i - 1].offset)) distinct++;
    }
    printf("  %s: %d entries, %d start with their title's first word, %d distinct targets\n", files[f], (int)a.count,
           titled, distinct + 1);
    CHECK(same);
    CHECK(titled == a.count);       /* Gutenberg TOC titles are the headings (or captions) they point to */
    CHECK(distinct + 1 == a.count); /* no two entries share a target */
    lr_free_outline(&a);
    lr_free_outline(&b);
    lr_doc_close(doc);
  }
  lr_shutdown();
  check_all_released();
}

static void search_validates_arguments(void) {
  init_or_die();
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(write_text_pdf(), &doc), LR_OK);
  if (!doc) return;
  lr_hits h = {7, (lr_hit*)&h};
  CHECK_FAILS_WITH(lr_search(NULL, "a", 10, &h), LR_E_ARG);
  CHECK(h.count == 0 && h.hits == NULL);
  CHECK_FAILS_WITH(lr_search(doc, NULL, 10, &h), LR_E_ARG);
  CHECK_FAILS_WITH(lr_search(doc, "a", 0, &h), LR_E_ARG);
  CHECK_FAILS_WITH(lr_search(doc, "a", -1, &h), LR_E_ARG);
  CHECK_FAILS_WITH(lr_search(doc, "a", 10, NULL), LR_E_ARG);
  /* Nothing to look for, or nothing found: LR_OK, no hits. */
  const char* empty[] = {"", "   ", "\xC2\xAD", "nowhere"};
  for (int i = 0; i < 4; i++) {
    CHECK_STATUS(lr_search(doc, empty[i], 10, &h), LR_OK);
    CHECK(h.count == 0 && h.hits == NULL);
  }
  lr_free_hits(NULL);
  lr_free_hits(&h);
  lr_doc_close(doc);
  lr_shutdown();
  check_all_released();
}

static void check_hits(lr_doc* doc, const char* query, int32_t max, const lr_hit* want, int n) {
  lr_hits h;
  CHECK_STATUS(lr_search(doc, query, max, &h), LR_OK);
  int ok = h.count == n;
  for (int i = 0; ok && i < n; i++)
    ok = h.hits[i].chapter == want[i].chapter && h.hits[i].start == want[i].start && h.hits[i].end == want[i].end;
  if (!ok) {
    fprintf(stderr, "  search \"%s\": %d hits:", query, (int)h.count);
    for (int i = 0; i < h.count; i++)
      fprintf(stderr, " %d:[%d,%d)", (int)h.hits[i].chapter, (int)h.hits[i].start, (int)h.hits[i].end);
    fprintf(stderr, ", want %d\n", n);
    g_failures++;
  }
  lr_free_hits(&h);
}

/* Over "Hello World\nSecond line": case-insensitive, whitespace matches either separator, no overlaps, max_hits. */
static void search_matches_chapter_text(void) {
  init_or_die();
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(write_text_pdf(), &doc), LR_OK);
  if (!doc) return;
  check_hits(doc, "world", 10, (lr_hit[]){{0, 6, 11}}, 1);
  check_hits(doc, "WORLD", 10, (lr_hit[]){{0, 6, 11}}, 1);
  check_hits(doc, "  hello \t  world ", 10, (lr_hit[]){{0, 0, 11}}, 1);   /* ' ' separator */
  check_hits(doc, "world second", 10, (lr_hit[]){{0, 6, 18}}, 1);         /* '\n' separator */
  check_hits(doc, "wor\xC2\xADld", 10, (lr_hit[]){{0, 6, 11}}, 1);         /* soft hyphen ignored */
  check_hits(doc, "l", 10, (lr_hit[]){{0, 2, 3}, {0, 3, 4}, {0, 9, 10}, {0, 19, 20}}, 4);
  check_hits(doc, "l", 2, (lr_hit[]){{0, 2, 3}, {0, 3, 4}}, 2);
  check_hits(doc, "ll", 10, (lr_hit[]){{0, 2, 4}}, 1);
  check_hits(doc, "worldsecond", 10, NULL, 0); /* a separator is not nothing */
  lr_doc_close(doc);

  /* Non-ASCII folding, and a reflowable book. */
  CHECK_STATUS(lr_doc_open(write_fb2("fold.fb2", "<p>Un CAF\xC3\x89 \xC3\xA0 Paris.</p><p>Caf\xC3\xA9 again.</p>"), &doc),
               LR_OK);
  if (doc) {
    lr_hits h;
    CHECK_STATUS(lr_search(doc, "caf\xC3\xA9", 10, &h), LR_OK);
    CHECK(h.count == 2);
    for (int32_t i = 0; i < h.count; i++) {
      char* s = text_range(doc, h.hits[i].chapter, h.hits[i].start, h.hits[i].end);
      CHECK(strcmp(s, "CAF\xC3\x89") == 0 || strcmp(s, "Caf\xC3\xA9") == 0);
      free(s);
    }
    lr_free_hits(&h);
    CHECK_STATUS(lr_search(doc, "paris. caf\xC3\xA9", 10, &h), LR_OK); /* across a paragraph break */
    CHECK(h.count == 1);
    lr_free_hits(&h);
    lr_doc_close(doc);
  }
  lr_shutdown();
  check_all_released();
}

/* F-ENG-08: every fixture phrase (expected.json) is found, in EPUB, MOBI, FB2 and PDF, whatever the case, and its
 * hit's chapter text is the phrase. */
static void search_finds_fixture_phrases(void) {
  init_or_die();
  int found = 0;
  for (int i = 0; i < LR_FIXTURE_COUNT; i++) {
    const lr_fixture* fx = &lr_fixtures[i];
    if (!fx->phrase || fx->password) continue;
    lr_doc* doc = NULL;
    CHECK_STATUS(lr_doc_open(fixture(fx->file), &doc), LR_OK);
    if (!doc) continue;
    char upper[512];
    size_t n = strlen(fx->phrase);
    for (size_t k = 0; k <= n && k < sizeof upper; k++)
      upper[k] = (char)(fx->phrase[k] >= 'a' && fx->phrase[k] <= 'z' ? fx->phrase[k] - 32 : fx->phrase[k]);
    upper[sizeof upper - 1] = '\0';
    for (int pass = 0; pass < 2; pass++) {
      lr_hits h;
      CHECK_STATUS(lr_search(doc, pass ? upper : fx->phrase, 500, &h), LR_OK);
      if (pass == 0) printf("  %-28s %d hit(s)", fx->file, (int)h.count);
      CHECK(h.count >= 1);
      for (int32_t k = 0; k < h.count; k++) {
        char* s = text_range(doc, h.hits[k].chapter, h.hits[k].start, h.hits[k].end);
        if (k == 0 && pass == 0) printf(", first in chapter %d at %d\n", (int)h.hits[k].chapter, (int)h.hits[k].start);
        CHECK(loosely_equal(s, fx->phrase));
        free(s);
      }
      if (h.count >= 1) found += pass == 0;
      lr_free_hits(&h);
    }
    lr_doc_close(doc);
  }
  CHECK(found >= 4);
  lr_shutdown();
  check_all_released();
}

/* ---------- runner ---------- */
typedef struct { const char* name; void (*fn)(void); } test_case;

/* ---------- fonts ---------- */
static char g_font_path[1024];
static const char* reader_font(const char* name) {
  snprintf(g_font_path, sizeof g_font_path, "%s/%s", LR_FONTS_DIR, name);
  return g_font_path;
}

static void register_font_validates_arguments(void) {
  lr_shutdown(); /* other cases leave the library initialised */
  CHECK_FAILS_WITH(lr_register_font("Lora", reader_font("Lora.ttf"), 0, 0), LR_E_ARG); /* not initialised */
  init_or_die();
  CHECK_FAILS_WITH(lr_register_font(NULL, reader_font("Lora.ttf"), 0, 0), LR_E_ARG);
  CHECK_FAILS_WITH(lr_register_font("", reader_font("Lora.ttf"), 0, 0), LR_E_ARG);
  CHECK_FAILS_WITH(lr_register_font("Lora", NULL, 0, 0), LR_E_ARG);
  CHECK_FAILS_WITH(lr_register_font("Lora", reader_font("Lora.ttf"), 2, 0), LR_E_ARG);
  CHECK_FAILS_WITH(lr_register_font("Lora", reader_font("Lora.ttf"), 0, -1), LR_E_ARG);
  CHECK_FAILS_WITH(lr_register_font("Lora", reader_font("no-such-font.ttf"), 0, 0), LR_E_OPEN);
  CHECK_FAILS_WITH(lr_register_font("Lora", fixture("expected.json"), 0, 0), LR_E_OPEN); /* not a font */
  CHECK_STATUS(lr_register_font("Lora", reader_font("Lora.ttf"), 0, 0), LR_OK);
  CHECK_STATUS(lr_register_font("Lora", reader_font("Lora.ttf"), 0, 0), LR_OK); /* again: replaces */
}

/* Sum of glyph widths and a checksum of (code unit, offset) for the first `limit` glyphs of chapter 1's first page,
 * laid out on a tall page so the page holds the same text whatever the font. */
static void chapter_one_metrics(lr_doc* doc, const char* css, int limit, double* width, long* checksum) {
  *width = 0;
  *checksum = 0;
  layout_pages(doc, 400, 100000, 12, css);
  lr_location loc = {1, 0};
  int32_t page = -1;
  CHECK_STATUS(lr_location_to_page(doc, loc, &page), LR_OK);
  lr_page_text text;
  CHECK_STATUS(lr_page_text_get(doc, page, &text), LR_OK);
  CHECK(text.count >= limit);
  for (int i = 0; i < text.count && i < limit; i++) {
    *width += text.glyphs[i].x1 - text.glyphs[i].x0;
    *checksum = *checksum * 31 + text.glyphs[i].ch * 7 + text.glyphs[i].offset;
  }
  lr_free_page_text(&text);
}

static void registered_font_changes_layout_not_text(void) {
  lr_shutdown();
  init_or_die();
  lr_doc* doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("pride-and-prejudice.epub"), &doc), LR_OK);
  if (!doc) return;
  const char* lora = "body { font-family: \"Lora\", serif !important; }";
  const char* manrope = "body { font-family: \"manrope\", sans-serif !important; }"; /* case-insensitive */
  double before, lora_w, manrope_w;
  long sum_before, sum_lora, sum_manrope;
  chapter_one_metrics(doc, lora, 300, &before, &sum_before); /* not registered yet: built-in fallback */
  CHECK_STATUS(lr_register_font("Lora", reader_font("Lora.ttf"), 0, 0), LR_OK);
  CHECK_STATUS(lr_register_font("Manrope", reader_font("Manrope.ttf"), 0, 0), LR_OK);
  lr_doc_close(doc);
  doc = NULL;
  CHECK_STATUS(lr_doc_open(fixture("pride-and-prejudice.epub"), &doc), LR_OK); /* fonts are cached per document */
  if (!doc) return;
  chapter_one_metrics(doc, lora, 300, &lora_w, &sum_lora);
  chapter_one_metrics(doc, manrope, 300, &manrope_w, &sum_manrope);
  if (fabs(lora_w - before) < 0.01 * before || fabs(manrope_w - lora_w) < 0.01 * lora_w) {
    fprintf(stderr, "  glyph widths: built-in %.1f, Lora %.1f, Manrope %.1f\n", before, lora_w, manrope_w);
    g_failures++;
  }
  CHECK(sum_before == sum_lora && sum_lora == sum_manrope); /* same characters at the same chapter offsets */
  lr_doc_close(doc);
  lr_shutdown();
  init_or_die();
}

static const test_case k_cases[] = {
  {"errors_before_init", errors_before_init}, /* must stay first: it needs a never-initialised library */
  {"init_validates_arguments", init_validates_arguments},
  {"open_validates_arguments", open_validates_arguments},
  {"open_missing_file", open_missing_file},
  {"fixtures", fixtures},
  {"fixed_layout_pages_map_one_to_one", fixed_layout_pages_map_one_to_one},
  {"reflowable_layout", reflowable_layout},
  {"page_size_and_range", page_size_and_range},
  {"garbage_inputs_do_not_crash", garbage_inputs_do_not_crash},
  {"text_file_opens_as_txt", text_file_opens_as_txt},
  {"image_file_opens_as_image", image_file_opens_as_image},
  {"text_layer_probe_looks_past_blank_pages", text_layer_probe_looks_past_blank_pages},
  {"metadata_title_and_author", metadata_title_and_author},
  {"last_error_is_thread_local", last_error_is_thread_local},
  {"shutdown_with_open_document", shutdown_with_open_document},
  {"parallel_documents", parallel_documents},
  {"shared_document_across_threads", shared_document_across_threads},
  {"utf8_path", utf8_path},
  {"render_tile_from_every_fixture", render_tile_from_every_fixture},
  {"render_tile_pixels", render_tile_pixels},
  {"relayout_invalidates_cached_pages", relayout_invalidates_cached_pages},
  {"invert_text_keeps_images", invert_text_keeps_images},
  {"cancel_queued_requests", cancel_queued_requests},
  {"cancel_running_request", cancel_running_request},
  {"render_tile_async_does_not_wait_for_document", render_tile_async_does_not_wait_for_document},
  {"close_document_with_queued_renders", close_document_with_queued_renders},
  {"shutdown_cancels_pending_renders", shutdown_cancels_pending_renders},
  {"shutdown_cancels_running_render", shutdown_cancels_running_render},
  {"page_cache_eviction", page_cache_eviction},
  {"render_tile_validates_arguments", render_tile_validates_arguments},
  {"failed_post_frees_pixels", failed_post_frees_pixels},
  {"render_cover_fits_the_box", render_cover_fits_the_box},
  {"render_stress_threads", render_stress_threads},
  {"open_does_not_layout_reflowable", open_does_not_layout_reflowable},
  {"on_demand_layout_serves_cover_text_search_outline", on_demand_layout_serves_cover_text_search_outline},
  {"text_validates_arguments", text_validates_arguments},
  {"page_text_of_a_pdf", page_text_of_a_pdf},
  {"reflowable_text_ignores_line_breaks", reflowable_text_ignores_line_breaks},
  {"page_text_rejects_layouts_that_change_content", page_text_rejects_layouts_that_change_content},
  {"page_text_spells_chapter_text", page_text_spells_chapter_text},
  {"chapter_text_is_stable_across_layouts", chapter_text_is_stable_across_layouts},
  {"outline_validates_arguments", outline_validates_arguments},
  {"outline_of_fixtures", outline_of_fixtures},
  {"outline_targets_headings_in_epubs", outline_targets_headings_in_epubs},
  {"outline_of_a_pdf_targets_mid_page", outline_of_a_pdf_targets_mid_page},
  {"outline_of_an_epub_is_stable_across_layouts", outline_of_an_epub_is_stable_across_layouts},
  {"search_validates_arguments", search_validates_arguments},
  {"search_matches_chapter_text", search_matches_chapter_text},
  {"search_finds_fixture_phrases", search_finds_fixture_phrases},
  {"register_font_validates_arguments", register_font_validates_arguments},
  {"registered_font_changes_layout_not_text", registered_font_changes_layout_not_text},
};

int main(int argc, char** argv) {
  size_t n = sizeof k_cases / sizeof k_cases[0];
  int ran = 0;
  for (size_t i = 0; i < n; i++) {
    if (argc > 1 && strcmp(argv[1], k_cases[i].name) != 0) continue;
    int before = g_failures;
    k_cases[i].fn();
    printf("%-40s %s\n", k_cases[i].name, g_failures == before ? "ok" : "FAILED");
    ran++;
  }
  if (ran == 0) {
    fprintf(stderr, "no test case named '%s'\n", argc > 1 ? argv[1] : "");
    return 2;
  }
  return g_failures == 0 ? 0 : 1;
}
