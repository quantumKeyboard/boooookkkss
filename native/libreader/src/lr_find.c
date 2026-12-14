/*
 * Outline and search. Both speak chapter-text offsets (lr_text.c), so neither depends on the current layout.
 *
 * Outline: entries come from MuPDF's outline of the instance chapter text is built from (reflowable: the reference
 * layout; fixed: the document itself). An entry's target is the first character drawn at or below its destination,
 * as a chapter-text offset. An entry without a target in this book (no link, an external URI, a dangling fragment)
 * takes the target of its first descendant that has one; when none has, it is left out with its descendants.
 * Levels start at 0. Nesting deeper than LR_OUTLINE_DEPTH is cut (hostile files).
 *
 * Search: over chapter text, chapter by chapter, holding the document mutex for one chapter at a time. Matching is
 * case-insensitive (simple 1:1 lower-casing of UTF-16 units, so offsets carry over) and every whitespace run in the
 * query matches one separator of the chapter text (' ' or '\n'); soft hyphens and leading/trailing whitespace in
 * the query are ignored. Matches do not overlap and never span chapters (fixed layout: pages, so a phrase broken
 * across a PDF page is not found). Chapters scanned that the cache does not hold are built and dropped
 * again, so a search does not evict the reader's chapters (but costs a full text extraction of the book).
 *
 * What is returned to the caller is malloc'd (lr_free_outline / lr_free_hits).
 */
#include "lr_internal.h"

#include <float.h>
#include <math.h>
#include <stdlib.h>
#include <string.h>

#define LR_OUTLINE_DEPTH 32

/* ---------- outline ---------- */

/* While the tree is walked, an item's `offset` holds its target page and `ys[i]` the y on it; the offsets are
 * computed afterwards, grouped by chapter, so each chapter's text before its pages is walked once. */
typedef struct {
  fz_context*      ctx;
  lr_outline_item* items;
  float*           ys;
  int              count, cap;
} item_list;

static void items_free(lr_outline_item* items, int from, int to) {
  for (int i = from; i < to; i++) free(items[i].title);
}

static void items_push(item_list* a, int level, const char* title) {
  fz_context* ctx = a->ctx;
  if (a->count == a->cap) {
    int grown = a->cap ? a->cap * 2 : 32;
    lr_outline_item* items = (lr_outline_item*)realloc(a->items, (size_t)grown * sizeof *items);
    if (!items) fz_throw(ctx, FZ_ERROR_SYSTEM, "out of memory (outline)");
    a->items = items;
    float* ys = (float*)realloc(a->ys, (size_t)grown * sizeof *ys);
    if (!ys) fz_throw(ctx, FZ_ERROR_SYSTEM, "out of memory (outline)");
    a->ys = ys;
    a->cap = grown;
  }
  size_t n = title ? strlen(title) : 0;
  char* copy = (char*)malloc(n + 1);
  if (!copy) fz_throw(ctx, FZ_ERROR_SYSTEM, "out of memory (outline title)");
  if (n) memcpy(copy, title, n);
  copy[n] = '\0';
  a->ys[a->count] = -FLT_MAX;
  a->items[a->count++] = (lr_outline_item){level, copy, -1, -1};
}

/* Resolves `uri` to a chapter, a page in it (reflowable) and a y; 0 when it points nowhere in this book. Throws
 * only for system errors (out of memory); a link MuPDF cannot follow counts as no target. */
static int resolve_target(lr_doc* doc, fz_document* src, const char* uri, int* out_chapter, int* out_page,
                          float* out_y) {
  fz_context* ctx = doc->ctx;
  if (!uri || !*uri || fz_is_external_link(ctx, uri)) return 0;
  int found = 0;
  fz_try(ctx) {
    float x = 0, y = 0;
    fz_location loc = fz_resolve_link(ctx, src, uri, &x, &y);
    int chapter = -1, page = 0;
    if (loc.chapter >= 0 && loc.page >= 0) {
      if (doc->reflowable) {
        chapter = loc.chapter;
        page = loc.page;
        if (chapter < doc->chapter_count && page >= fz_count_chapter_pages(ctx, src, chapter)) chapter = -1;
      } else {
        chapter = fz_page_number_from_location(ctx, src, loc);
      }
    }
    if (chapter >= 0 && chapter < doc->chapter_count) {
      *out_chapter = chapter;
      *out_page = page;
      *out_y = isfinite(y) ? y : -FLT_MAX;
      found = 1;
    }
  }
  fz_catch(ctx) {
    if (fz_caught(ctx) == FZ_ERROR_SYSTEM) fz_rethrow(ctx);
    fz_ignore_error(ctx);
    found = 0;
  }
  return found;
}

static void walk_outline(lr_doc* doc, fz_document* src, fz_outline* node, int level, item_list* a) {
  for (; node; node = node->next) {
    int at = a->count;
    items_push(a, level, node->title);
    int chapter = -1, page = -1;
    float y = -FLT_MAX;
    if (resolve_target(doc, src, node->uri, &chapter, &page, &y)) {
      a->items[at].chapter = chapter;
      a->items[at].offset = page;
      a->ys[at] = y;
    }
    if (node->down && level + 1 < LR_OUTLINE_DEPTH) walk_outline(doc, src, node->down, level + 1, a);
    if (a->items[at].chapter >= 0) continue;
    /* No target of its own: borrow the first one in its subtree (items at+1 .. count-1), or drop the subtree. */
    int i = at + 1;
    while (i < a->count && a->items[i].chapter < 0) i++;
    if (i < a->count) {
      a->items[at].chapter = a->items[i].chapter;
      a->items[at].offset = a->items[i].offset;
      a->ys[at] = a->ys[i];
    } else {
      items_free(a->items, at, a->count);
      a->count = at;
    }
  }
}

static int by_y(const void* a, const void* b) {
  float ya = *(const float*)a, yb = *(const float*)b;
  return (ya > yb) - (ya < yb);
}

/* Turns every item's (page, y) into a chapter-text offset. Reflowable: grouped by chapter and page, so each
 * chapter's text before the last page any entry targets is walked once, and each targeted page is extracted once
 * for all its entries (a chapter of the reference layout is often one tall page with many headings). Throws. */
static void compute_offsets(lr_doc* doc, fz_document* src, item_list* a) {
  fz_context* ctx = doc->ctx;
  if (a->count == 0) return;
  if (!doc->reflowable) {
    for (int i = 0; i < a->count; i++)
      a->items[i].offset = lr_text_offset_at(doc, src, a->items[i].chapter, 0, a->ys[i]);
    return;
  }
  /* `pages` keeps each item's target page while `items[].offset` is overwritten. */
  int* pages = fz_malloc_array(ctx, (size_t)a->count, int);
  unsigned char* done = NULL;
  int* len = NULL;
  unsigned char* started = NULL;
  float* ys = NULL;
  int* out = NULL;
  fz_var(done);
  fz_var(len);
  fz_var(started);
  fz_var(ys);
  fz_var(out);
  fz_try(ctx) {
    for (int i = 0; i < a->count; i++) pages[i] = a->items[i].offset;
    done = fz_calloc(ctx, (size_t)a->count, 1);
    ys = fz_malloc_array(ctx, (size_t)a->count, float);
    out = fz_malloc_array(ctx, (size_t)a->count, int);
    for (int i = 0; i < a->count; i++) {
      if (done[i]) continue;
      int chapter = a->items[i].chapter, last = 0;
      for (int j = i; j < a->count; j++)
        if (a->items[j].chapter == chapter && pages[j] > last) last = pages[j];
      len = fz_malloc_array(ctx, (size_t)last + 1, int);
      started = fz_malloc(ctx, (size_t)last + 1);
      lr_text_page_prefixes(doc, src, chapter, last + 1, len, started);
      for (int j = i; j < a->count; j++) {
        if (done[j] || a->items[j].chapter != chapter) continue;
        int page = pages[j], n = 0;
        for (int k = j; k < a->count; k++)
          if (!done[k] && a->items[k].chapter == chapter && pages[k] == page) ys[n++] = a->ys[k];
        qsort(ys, (size_t)n, sizeof *ys, by_y);
        lr_text_offsets_in_page(doc, src, chapter, page, ys, n, len[page], started[page], out);
        for (int k = j; k < a->count; k++) {
          if (done[k] || a->items[k].chapter != chapter || pages[k] != page) continue;
          int m = 0;
          while (m + 1 < n && ys[m] < a->ys[k]) m++;
          a->items[k].offset = out[m];
          done[k] = 1;
        }
      }
      fz_free(ctx, len);
      fz_free(ctx, started);
      len = NULL;
      started = NULL;
    }
  }
  fz_always(ctx) {
    fz_free(ctx, len);
    fz_free(ctx, started);
    fz_free(ctx, ys);
    fz_free(ctx, out);
    fz_free(ctx, done);
    fz_free(ctx, pages);
  }
  fz_catch(ctx)
    fz_rethrow(ctx);
}

LR_API lr_status lr_outline_get(lr_doc* doc, lr_outline* out) {
  if (!out) return lr_fail(LR_E_ARG, "lr_outline_get: out is NULL");
  memset(out, 0, sizeof *out);
  if (!doc) return lr_fail(LR_E_ARG, "lr_outline_get: doc is NULL");

  lr_mutex_lock(doc->mutex);
  fz_context* ctx = doc->ctx;
  lr_status status = lr_doc_ensure_layout(doc);
  if (status != LR_OK) {
    lr_mutex_unlock(doc->mutex);
    return status;
  }
  item_list a = {ctx, NULL, NULL, 0, 0};
  fz_outline* outline = NULL;
  fz_var(a);
  fz_var(outline);
  fz_try(ctx) {
    fz_document* src = doc->reflowable ? lr_text_reference(doc) : doc->fz;
    outline = fz_load_outline(ctx, src);
    walk_outline(doc, src, outline, 0, &a);
    compute_offsets(doc, src, &a);
  }
  fz_always(ctx)
    fz_drop_outline(ctx, outline);
  fz_catch(ctx) {
    items_free(a.items, 0, a.count);
    free(a.items);
    a.items = NULL;
    a.count = 0;
    status = lr_fail_caught(ctx, LR_E_INTERNAL, "lr_outline_get");
  }
  lr_mutex_unlock(doc->mutex);
  free(a.ys);
  if (status != LR_OK) return status;
  if (a.count == 0) {
    free(a.items);
    return LR_OK;
  }
  lr_count(LR_COUNT_TEXT_BUFFERS, 1 + a.count); /* the array and every title */
  out->count = a.count;
  out->items = a.items;
  return LR_OK;
}

LR_API void lr_free_outline(lr_outline* outline) {
  if (!outline) return;
  if (outline->items) {
    items_free(outline->items, 0, outline->count);
    lr_count(LR_COUNT_TEXT_BUFFERS, -(1 + (int64_t)outline->count));
    free(outline->items);
  }
  memset(outline, 0, sizeof *outline);
}

/* ---------- search ---------- */

/* Simple lower-casing of one UTF-16 unit; surrogates and anything that would leave the BMP stay as they are. */
static uint16_t fold(uint16_t u) {
  if (u == '\n') return ' '; /* both separators match a query space */
  if (u >= 0xD800 && u <= 0xDFFF) return u;
  int c = fz_tolower(u);
  return c > 0 && c <= 0xFFFF ? (uint16_t)c : u;
}

/* The query as folded UTF-16 with whitespace runs collapsed to one ' ', trimmed, soft hyphens removed. Malloc'd
 * (NULL only on OOM); *out_len may be 0. */
static uint16_t* fold_query(const char* utf8, int* out_len) {
  size_t bytes = strlen(utf8);
  uint16_t* q = (uint16_t*)malloc((bytes + 1) * sizeof *q); /* a UTF-8 byte never yields more than one unit */
  if (!q) return NULL;
  int len = 0, pending = 0;
  for (const char* p = utf8; *p;) {
    int c;
    p += fz_chartorune(&c, p);
    if (c == 0xAD) continue;
    if (lr_text_is_space(c)) {
      pending = 1;
      continue;
    }
    if (pending && len > 0) q[len++] = ' ';
    pending = 0;
    if (c >= 0x10000) {
      c -= 0x10000;
      q[len++] = (uint16_t)(0xD800 + (c >> 10));
      q[len++] = (uint16_t)(0xDC00 + (c & 0x3FF));
    } else {
      q[len++] = fold((uint16_t)c);
    }
  }
  *out_len = len;
  return q;
}

typedef struct {
  lr_hit* hits;
  int     count, cap, max;
} hit_list;

/* Appends the non-overlapping matches of q (folded) in `text`. 0 on OOM. */
static int find_in(const uint16_t* text, int len, const uint16_t* q, int qlen, int chapter, hit_list* h) {
  for (int i = 0; i + qlen <= len && h->count < h->max;) {
    int j = 0;
    while (j < qlen && fold(text[i + j]) == q[j]) j++;
    if (j < qlen) {
      i++;
      continue;
    }
    if (h->count == h->cap) {
      int grown = h->cap ? h->cap * 2 : 16;
      if (grown > h->max) grown = h->max;
      lr_hit* hits = (lr_hit*)realloc(h->hits, (size_t)grown * sizeof *hits);
      if (!hits) return 0;
      h->hits = hits;
      h->cap = grown;
    }
    h->hits[h->count++] = (lr_hit){chapter, i, i + qlen};
    i += qlen;
  }
  return 1;
}

LR_API lr_status lr_search(lr_doc* doc, const char* utf8_query, int32_t max_hits, lr_hits* out) {
  if (!out) return lr_fail(LR_E_ARG, "lr_search: out is NULL");
  memset(out, 0, sizeof *out);
  if (!doc || !utf8_query) return lr_fail(LR_E_ARG, "lr_search: doc and utf8_query must not be NULL");
  if (max_hits <= 0) return lr_fail(LR_E_ARG, "lr_search: max_hits %d must be positive", (int)max_hits);

  int qlen = 0;
  uint16_t* q = fold_query(utf8_query, &qlen);
  if (!q) return lr_fail(LR_E_OOM, "lr_search: out of memory");
  hit_list h = {NULL, 0, 0, max_hits};
  lr_status status = LR_OK;
  for (int chapter = 0; qlen > 0 && status == LR_OK && h.count < h.max; chapter++) {
    lr_mutex_lock(doc->mutex);
    status = lr_doc_ensure_layout(doc);
    if (status != LR_OK) {
      lr_mutex_unlock(doc->mutex);
      break;
    }
    if (chapter >= doc->chapter_count) {
      lr_mutex_unlock(doc->mutex);
      break;
    }
    fz_context* ctx = doc->ctx;
    lr_chapter_view view = {0};
    fz_var(view);
    fz_try(ctx) {
      lr_text_chapter(doc, chapter, &view);
      if (!find_in(view.text, view.len, q, qlen, chapter, &h)) fz_throw(ctx, FZ_ERROR_SYSTEM, "out of memory (hits)");
    }
    fz_always(ctx)
      lr_text_chapter_drop(doc, &view);
    fz_catch(ctx)
      status = lr_fail_caught(ctx, LR_E_INTERNAL, "lr_search");
    lr_mutex_unlock(doc->mutex);
  }
  free(q);
  if (status != LR_OK || h.count == 0) {
    free(h.hits);
    return status;
  }
  lr_count(LR_COUNT_TEXT_BUFFERS, 1);
  out->count = h.count;
  out->hits = h.hits;
  return LR_OK;
}

LR_API void lr_free_hits(lr_hits* hits) {
  if (!hits) return;
  if (hits->hits) {
    lr_count(LR_COUNT_TEXT_BUFFERS, -1);
    free(hits->hits);
  }
  memset(hits, 0, sizeof *hits);
}
