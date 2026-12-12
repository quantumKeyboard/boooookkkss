/*
 * C tests for libreader (run by `bash scripts/verify.sh --native` through CTest).
 *   lr_tests            run every case
 *   lr_tests <case>     run one case (CTest registers one entry per case)
 * Fixture expectations come from fixtures/expected.json (generated into lr_fixtures_gen.h).
 */
#include "libreader.h"
#include "lr_fixtures_gen.h"
#include "lr_test_threads.h"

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

/* ---------- runner ---------- */
typedef struct { const char* name; void (*fn)(void); } test_case;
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
