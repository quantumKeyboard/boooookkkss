/*
 * Text: page glyphs with chapter offsets that do not depend on the layout, and chapter text.
 *
 * Chapter text is a function of the book file alone (ADR 0004: anchors are (chapter, UTF-16 offset)):
 *  - Content: every character MuPDF draws except whitespace and U+00AD. MuPDF draws each flow node once, in flow
 *    order, so this sequence is the same in every layout. (A soft hyphen is drawn only where it breaks a line; a
 *    space only where it does not.)
 *  - Separators between content characters (' ' or '\n') come from a REFERENCE layout, never from the current one:
 *    in one layout a line that wrapped at a space looks exactly like one that wrapped after "-" or between CJK
 *    characters. Fixed-layout documents are their own reference (chapter == page). Reflowable ones open the file a
 *    second time and lay it out once with very wide, very tall pages and publisher CSS only, so paragraphs do not
 *    wrap; there a new line or block means '\n', whitespace inside a line ' '.
 *  - Page text maps the k-th content code unit of a chapter in the current layout to the k-th content code unit of
 *    the chapter text, and checks that they are the same character. Separators are reported as glyphs too (empty
 *    box at the left edge of the content glyph that follows them, on its page), so the glyphs of a chapter's pages,
 *    in order, spell its chapter text exactly, with offsets 0, 1, 2, ...
 *
 * Limits (known, accepted for now):
 *  - User CSS is not applied to the reference, so user CSS must not change WHAT is drawn (display:none, generated
 *    content): the per-page character checks then fail loudly with LR_E_INTERNAL rather than return wrong offsets.
 *  - Separators depend on where the reference layout wraps: a paragraph longer than its line (~16k characters) or
 *    a publisher max-width gets '\n' at a font-dependent place. Anchors synced between devices assume the same
 *    MuPDF build and fonts on both.
 *  - The first page text of a chapter in a layout extracts every page of the chapter (under the document mutex).
 *
 * Every function here runs under doc->mutex on doc->ctx. Internal state uses MuPDF's allocator; what is returned to
 * the caller is malloc'd (lr_free_page_text / lr_free_string).
 */
#include "lr_internal.h"

#include <stdlib.h>
#include <string.h>

/* Reference layout for reflowable documents. Wide enough that a paragraph of ~16000 characters fits one line. */
#define LR_REF_PAGE_W 100000.0f
#define LR_REF_PAGE_H 100000.0f
#define LR_REF_FONT 12.0f

/* Chapter texts kept per document (they do not depend on the layout). */
#define LR_CHAPTER_CACHE 4

/* Longest chapter text, in UTF-16 units (keeps every size computation far from int overflow). */
#define LR_MAX_TEXT_UNITS (1 << 28)

typedef struct {
  int       chapter;   /* -1 = empty slot */
  uint16_t* text;      /* chapter text, UTF-16 */
  int       len;
  int*      content;   /* content[k] = offset in text of the k-th content code unit */
  int       count;
  uint64_t  last_used;
} chapter_text;

struct lr_text {
  fz_document* ref;    /* reflowable: the reference-layout instance; NULL until first needed */
  chapter_text chapters[LR_CHAPTER_CACHE];
  uint64_t     tick;
  /* Current layout, per chapter: index of the first content unit of each of its pages (pages + 1 entries).
   * NULL until counted; dropped by every layout. */
  int**        page_starts;
  int          page_starts_len;
};

/* ---------- collecting characters from structured text ---------- */

enum { SEP_NONE = 0, SEP_SPACE = 1, SEP_LINE = 2 };
enum { SINK_COUNT, SINK_PAGE, SINK_CHAPTER };

typedef struct {
  fz_context* ctx;
  int         mode;
  int         pending;  /* strongest separator seen since the last content character */
  int         started;  /* a content character has been seen */
  uint16_t*   units;    /* PAGE: content units; CHAPTER: text with separators */
  fz_rect*    boxes;    /* PAGE: box of each unit */
  int         len, cap;
  int*        content;  /* CHAPTER: offsets of the content units */
  int         ccap;
  int         count;    /* content units seen */
  int         stop;     /* ignore everything from the first character whose centre is at or below stop_y */
  float       stop_y;
  int         stopped;
  const float* marks;   /* ascending ys: where each would stop, recorded in mark_out without stopping */
  int*        mark_out; /* the offset a stop there gives (len, +1 for a pending separator), -1 before any text */
  int         mark_count, mark_next;
} sink;

static void sink_drop(sink* s) {
  fz_free(s->ctx, s->units);
  fz_free(s->ctx, s->boxes);
  fz_free(s->ctx, s->content);
  s->units = NULL;
  s->boxes = NULL;
  s->content = NULL;
}

int lr_text_is_space(int c) {
  return c <= 0x20 || (c >= 0x7F && c <= 0xA0) || c == 0x1680 || (c >= 0x2000 && c <= 0x200B) || c == 0x2028 ||
         c == 0x2029 || c == 0x202F || c == 0x205F || c == 0x3000 || c == 0xFEFF;
}

static void push_unit(sink* s, uint16_t unit, fz_rect box, int is_content) {
  fz_context* ctx = s->ctx;
  if (is_content) s->count++;
  if (s->mode == SINK_COUNT) return;
  if (s->len >= LR_MAX_TEXT_UNITS) fz_throw(ctx, FZ_ERROR_LIMIT, "chapter text too long");
  if (s->len == s->cap) {
    int grown = s->cap ? s->cap * 2 : 1024;
    s->units = fz_realloc_array(ctx, s->units, (size_t)grown, uint16_t);
    if (s->mode == SINK_PAGE) s->boxes = fz_realloc_array(ctx, s->boxes, (size_t)grown, fz_rect);
    s->cap = grown;
  }
  if (s->mode == SINK_CHAPTER && is_content) {
    if (s->count > s->ccap) {
      int grown = s->ccap ? s->ccap * 2 : 1024;
      s->content = fz_realloc_array(ctx, s->content, (size_t)grown, int);
      s->ccap = grown;
    }
    s->content[s->count - 1] = s->len;
  }
  if (s->mode == SINK_PAGE) s->boxes[s->len] = box;
  s->units[s->len++] = unit;
}

static void sink_break(sink* s, int level) {
  if (s->stopped) return; /* keep the separator before the character we stopped at */
  if (level > s->pending) s->pending = level;
}

static void sink_char(sink* s, int c, fz_rect box) {
  if (c == 0xAD || c <= 0 || c > 0x10FFFF) return;
  if (lr_text_is_space(c)) {
    sink_break(s, SEP_SPACE);
    return;
  }
  while (s->mark_next < s->mark_count && 0.5f * (box.y0 + box.y1) >= s->marks[s->mark_next])
    s->mark_out[s->mark_next++] = s->started ? s->len + (s->pending != SEP_NONE ? 1 : 0) : -1;
  if (s->stop && (s->stopped || (s->stopped = 0.5f * (box.y0 + box.y1) >= s->stop_y))) return;
  if (s->mode == SINK_CHAPTER && s->started && s->pending != SEP_NONE)
    push_unit(s, s->pending == SEP_LINE ? '\n' : ' ', box, 0);
  s->pending = SEP_NONE;
  s->started = 1;
  if (c >= 0x10000) {
    c -= 0x10000;
    push_unit(s, (uint16_t)(0xD800 + (c >> 10)), box, 1);
    push_unit(s, (uint16_t)(0xDC00 + (c & 0x3FF)), box, 1);
  } else {
    push_unit(s, (uint16_t)c, box, 1);
  }
}

/* True when `b` sits on a new line below `a`, rather than beside it (a superscript, a drop cap). */
static int line_below(fz_rect a, fz_rect b) {
  float overlap = fz_min(a.y1, b.y1) - fz_max(a.y0, b.y0);
  float height = fz_min(a.y1 - a.y0, b.y1 - b.y0);
  return overlap < 0.5f * height;
}

static void walk_blocks(fz_stext_block* block, sink* s) {
  for (; block; block = block->next) {
    if (block->type == FZ_STEXT_BLOCK_STRUCT) {
      if (block->u.s.down) walk_blocks(block->u.s.down->first_block, s);
      continue;
    }
    if (block->type != FZ_STEXT_BLOCK_TEXT) continue;
    sink_break(s, SEP_LINE);
    fz_stext_line* prev = NULL;
    for (fz_stext_line* line = block->u.t.first_line; line; line = line->next) {
      if (prev && line_below(prev->bbox, line->bbox)) sink_break(s, SEP_LINE);
      for (fz_stext_char* ch = line->first_char; ch; ch = ch->next) sink_char(s, ch->c, fz_rect_from_quad(ch->quad));
      prev = line;
    }
  }
}

/* The same structured-text options for every extraction, or counts would differ between them. Fixed-layout pages
 * clip to the page box (text off the page is not visible); reflowable ones do not, as what a clip removes would
 * depend on the layout. */
static void text_options(fz_context* ctx, int reflowable, int images, fz_stext_options* opts) {
  fz_init_stext_options(ctx, opts);
  if (reflowable) opts->flags &= ~FZ_STEXT_CLIP;
  if (images) opts->flags |= FZ_STEXT_PRESERVE_IMAGES;
}

/* Feeds one page's characters to `s`. Throws. */
static void walk_page(fz_context* ctx, fz_page* page, int reflowable, sink* s) {
  fz_stext_page* text = NULL;
  fz_stext_options opts;
  text_options(ctx, reflowable, 0, &opts);
  fz_var(text);
  fz_try(ctx) {
    text = fz_new_stext_page_from_page(ctx, page, &opts);
    walk_blocks(text->first_block, s);
  }
  fz_always(ctx)
    fz_drop_stext_page(ctx, text);
  fz_catch(ctx)
    fz_rethrow(ctx);
}

/* Feeds page `number` of `doc` (global index; or of `chapter` when chapter >= 0) to `s`. Throws. */
static void walk_loaded_page(fz_context* ctx, fz_document* doc, int reflowable, int chapter, int number, sink* s) {
  fz_page* page = NULL;
  fz_var(page);
  fz_try(ctx) {
    page = chapter >= 0 ? fz_load_chapter_page(ctx, doc, chapter, number) : fz_load_page(ctx, doc, number);
    walk_page(ctx, page, reflowable, s);
  }
  fz_always(ctx)
    fz_drop_page(ctx, page);
  fz_catch(ctx)
    fz_rethrow(ctx);
}

/* ---------- per-document state ---------- */

static lr_text* text_state(lr_doc* doc) {
  if (!doc->text) {
    lr_text* t = fz_malloc_struct(doc->ctx, lr_text); /* throws */
    for (int i = 0; i < LR_CHAPTER_CACHE; i++) t->chapters[i].chapter = -1;
    doc->text = t;
  }
  return doc->text;
}

static void drop_chapter_text(fz_context* ctx, chapter_text* ct) {
  fz_free(ctx, ct->text);
  fz_free(ctx, ct->content);
  memset(ct, 0, sizeof *ct);
  ct->chapter = -1;
}

void lr_text_forget_layout(lr_doc* doc) {
  lr_text* t = doc->text;
  if (!t || !t->page_starts) return;
  for (int i = 0; i < t->page_starts_len; i++) fz_free(doc->ctx, t->page_starts[i]);
  fz_free(doc->ctx, t->page_starts);
  t->page_starts = NULL;
  t->page_starts_len = 0;
}

void lr_text_free(lr_doc* doc) {
  lr_text* t = doc->text;
  if (!t) return;
  fz_context* ctx = doc->ctx;
  lr_text_forget_layout(doc);
  for (int i = 0; i < LR_CHAPTER_CACHE; i++) drop_chapter_text(ctx, &t->chapters[i]);
  fz_try(ctx)
    fz_drop_document(ctx, t->ref);
  fz_catch(ctx)
    fz_convert_error(ctx, NULL); /* nothing useful to report from a close */
  fz_free(ctx, t);
  doc->text = NULL;
}

/* The reflowable reference instance, opened and laid out on first use. Throws. */
static fz_document* reference_doc(lr_doc* doc) {
  fz_context* ctx = doc->ctx;
  lr_text* t = text_state(doc);
  if (t->ref) return t->ref;
  fz_document* ref = fz_open_document(ctx, doc->path);
  fz_try(ctx) {
    if (fz_needs_password(ctx, ref)) fz_throw(ctx, FZ_ERROR_FORMAT, "the file now needs a password");
    fz_style_document(ctx, ref, 1, NULL);
    fz_layout_document(ctx, ref, LR_REF_PAGE_W, LR_REF_PAGE_H, LR_REF_FONT);
    if (fz_count_chapters(ctx, ref) != fz_count_chapters(ctx, doc->fz))
      fz_throw(ctx, FZ_ERROR_FORMAT, "the file changed since it was opened");
  }
  fz_catch(ctx) {
    fz_drop_document(ctx, ref);
    fz_rethrow(ctx);
  }
  t->ref = ref;
  return ref;
}

/* Builds the text of `chapter` into a SINK_CHAPTER sink. Throws (the sink is then already dropped). */
static void build_chapter_text(lr_doc* doc, int chapter, sink* s) {
  fz_context* ctx = doc->ctx;
  fz_try(ctx) {
    if (doc->reflowable) {
      fz_document* ref = reference_doc(doc);
      int pages = fz_count_chapter_pages(ctx, ref, chapter);
      for (int i = 0; i < pages; i++) walk_loaded_page(ctx, ref, 1, chapter, i, s);
    } else {
      walk_loaded_page(ctx, doc->fz, 0, -1, chapter, s);
    }
  }
  fz_catch(ctx) {
    sink_drop(s);
    fz_rethrow(ctx);
  }
}

static chapter_text* cached_chapter_text(lr_text* t, int chapter) {
  for (int i = 0; i < LR_CHAPTER_CACHE; i++) {
    chapter_text* ct = &t->chapters[i];
    if (ct->chapter == chapter) {
      ct->last_used = ++t->tick;
      return ct;
    }
  }
  return NULL;
}

/* The text of `chapter` (0 <= chapter < doc->chapter_count), from the cache or built now. Throws. */
static chapter_text* get_chapter_text(lr_doc* doc, int chapter) {
  fz_context* ctx = doc->ctx;
  lr_text* t = text_state(doc);
  chapter_text* hit = cached_chapter_text(t, chapter);
  if (hit) return hit;
  chapter_text* slot = &t->chapters[0];
  for (int i = 0; i < LR_CHAPTER_CACHE; i++) {
    chapter_text* ct = &t->chapters[i];
    if (slot->chapter >= 0 && (ct->chapter < 0 || ct->last_used < slot->last_used)) slot = ct;
  }

  sink s = {ctx, SINK_CHAPTER};
  build_chapter_text(doc, chapter, &s);
  drop_chapter_text(ctx, slot);
  slot->chapter = chapter;
  slot->text = s.units;
  slot->len = s.len;
  slot->content = s.content;
  slot->count = s.count;
  slot->last_used = ++t->tick;
  return slot;
}

/* Reflowable: content-unit index at the start of each page of `chapter` in the current layout (pages + 1 entries).
 * Counting means extracting the text of every page of the chapter once per layout. Throws. */
static const int* chapter_page_starts(lr_doc* doc, int chapter, int chapter_count) {
  fz_context* ctx = doc->ctx;
  lr_text* t = text_state(doc);
  if (!t->page_starts) {
    t->page_starts = fz_calloc(ctx, (size_t)doc->chapter_count, sizeof *t->page_starts);
    t->page_starts_len = doc->chapter_count;
  }
  if (t->page_starts[chapter]) return t->page_starts[chapter];

  int first = doc->chapter_first_page[chapter];
  int pages = doc->chapter_first_page[chapter + 1] - first;
  int* starts = fz_malloc_array(ctx, (size_t)pages + 1, int);
  fz_try(ctx) {
    int k = 0;
    for (int i = 0; i < pages; i++) {
      sink s = {ctx, SINK_COUNT};
      starts[i] = k;
      walk_loaded_page(ctx, doc->fz, 1, -1, first + i, &s);
      k += s.count;
    }
    starts[pages] = k;
    if (k != chapter_count)
      fz_throw(ctx, FZ_ERROR_FORMAT, "chapter %d: its pages show %d characters but its text has %d", chapter, k,
               chapter_count);
  }
  fz_catch(ctx) {
    fz_free(ctx, starts);
    fz_rethrow(ctx);
  }
  t->page_starts[chapter] = starts;
  return starts;
}

/* ---------- for lr_find.c ---------- */

void lr_text_chapter(lr_doc* doc, int chapter, lr_chapter_view* out) {
  memset(out, 0, sizeof *out);
  chapter_text* ct = cached_chapter_text(text_state(doc), chapter);
  if (ct) {
    out->text = ct->text;
    out->len = ct->len;
    out->content = ct->content;
    out->count = ct->count;
    return;
  }
  sink s = {doc->ctx, SINK_CHAPTER};
  build_chapter_text(doc, chapter, &s);
  out->text = s.units;
  out->len = s.len;
  out->content = s.content;
  out->count = s.count;
  out->owned = 1;
}

void lr_text_chapter_drop(lr_doc* doc, lr_chapter_view* view) {
  if (view->owned) {
    fz_free(doc->ctx, (void*)view->text);
    fz_free(doc->ctx, (void*)view->content);
  }
  memset(view, 0, sizeof *view);
}

fz_document* lr_text_reference(lr_doc* doc) { return reference_doc(doc); }

int lr_text_offset_at(lr_doc* doc, fz_document* src, int chapter, int page, float y) {
  fz_context* ctx = doc->ctx;
  sink s = {ctx, SINK_CHAPTER};
  fz_var(s);
  fz_try(ctx) {
    if (!doc->reflowable) {
      s.stop = 1;
      s.stop_y = y;
      walk_loaded_page(ctx, src, 0, -1, chapter, &s);
    } else {
      for (int i = 0; i < page; i++) walk_loaded_page(ctx, src, 1, chapter, i, &s);
      s.stop = 1;
      s.stop_y = y;
      walk_loaded_page(ctx, src, 1, chapter, page, &s);
    }
  }
  fz_always(ctx)
    sink_drop(&s);
  fz_catch(ctx)
    fz_rethrow(ctx);
  /* The text walked so far is a prefix of the chapter text; the character we stopped at follows its separator. */
  return s.len + (s.stopped && s.started && s.pending != SEP_NONE ? 1 : 0);
}

void lr_text_page_prefixes(lr_doc* doc, fz_document* src, int chapter, int pages, int* len, unsigned char* started) {
  fz_context* ctx = doc->ctx;
  sink s = {ctx, SINK_CHAPTER};
  fz_var(s);
  fz_try(ctx) {
    for (int i = 0; i < pages; i++) {
      len[i] = s.len;
      started[i] = (unsigned char)s.started;
      if (i + 1 < pages) walk_loaded_page(ctx, src, 1, chapter, i, &s);
    }
  }
  fz_always(ctx)
    sink_drop(&s);
  fz_catch(ctx)
    fz_rethrow(ctx);
}

void lr_text_offsets_in_page(lr_doc* doc, fz_document* src, int chapter, int page, const float* ys, int n,
                             int prefix_len, int prefix_started, int* out) {
  fz_context* ctx = doc->ctx;
  sink s = {ctx, SINK_CHAPTER};
  s.marks = ys;
  s.mark_out = out;
  s.mark_count = n;
  fz_var(s);
  fz_try(ctx)
    walk_loaded_page(ctx, src, 1, chapter, page, &s);
  fz_always(ctx)
    sink_drop(&s);
  fz_catch(ctx)
    fz_rethrow(ctx);
  /* As lr_text_offset_at walking the prefix first: the page's first character follows a separator when text came
   * before it; a y below everything on the page gives the end of the text so far (the prefix, on a page that shows
   * nothing). */
  int lead = prefix_len + (prefix_started ? 1 : 0);
  for (int i = 0; i < n; i++) {
    if (i < s.mark_next) out[i] = out[i] < 0 ? lead : lead + out[i];
    else out[i] = s.started ? lead + s.len : prefix_len;
  }
}

/* ---------- API ---------- */

LR_API lr_status lr_page_text_get(lr_doc* doc, int32_t page, lr_page_text* out) {
  if (!out) return lr_fail(LR_E_ARG, "lr_page_text_get: out is NULL");
  memset(out, 0, sizeof *out);
  if (!doc) return lr_fail(LR_E_ARG, "lr_page_text_get: doc is NULL");

  lr_mutex_lock(doc->mutex);
  lr_status status = lr_doc_check_page(doc, page, "lr_page_text_get");
  if (status != LR_OK) {
    lr_mutex_unlock(doc->mutex);
    return status;
  }
  fz_context* ctx = doc->ctx;
  fz_display_list* list = NULL;
  fz_stext_page* stext = NULL;
  float* rects = NULL;
  int rect_count = 0, rect_cap = 0;
  sink s = {ctx, SINK_PAGE};
  lr_glyph* glyphs = NULL;
  float* images = NULL;
  int glyph_count = 0;
  fz_var(list);
  fz_var(stext);
  fz_var(rects);
  fz_var(rect_count);
  fz_var(glyphs);
  fz_var(images);
  fz_var(glyph_count);
  fz_var(s);
  fz_try(ctx) {
    lr_location loc;
    lr_doc_locate(doc, page, &loc);
    chapter_text* ct = get_chapter_text(doc, loc.chapter);
    int start = 0, end = ct->count;
    if (doc->reflowable) {
      const int* starts = chapter_page_starts(doc, loc.chapter, ct->count);
      start = starts[loc.page_in_chapter];
      end = starts[loc.page_in_chapter + 1];
    }

    fz_rect bounds;
    float* unused_images = NULL;
    int unused_count = 0;
    lr_doc_page_list(doc, page, 0, &list, &bounds, &unused_images, &unused_count); /* shares the render cache */
    fz_stext_options opts;
    text_options(ctx, doc->reflowable, 1, &opts);
    stext = fz_new_stext_page_from_display_list(ctx, list, &opts);
    walk_blocks(stext->first_block, &s);
    lr_collect_image_blocks(ctx, stext->first_block, &rects, &rect_count, &rect_cap);
    if (s.count != end - start)
      fz_throw(ctx, FZ_ERROR_FORMAT, "page %d shows %d characters, its chapter text expects %d", (int)page, s.count,
               end - start);

    /* Content units plus the separators before each. */
    int total = 0;
    for (int k = start; k < end; k++) total += ct->content[k] - (k > 0 ? ct->content[k - 1] + 1 : 0) + 1;
    if (total > 0) {
      glyphs = (lr_glyph*)malloc((size_t)total * sizeof *glyphs);
      if (!glyphs) fz_throw(ctx, FZ_ERROR_SYSTEM, "out of memory (%d glyphs)", total);
    }
    for (int i = 0; i < s.count; i++) {
      int k = start + i;
      int at = ct->content[k];
      fz_rect b = s.boxes[i];
      if (ct->text[at] != s.units[i])
        fz_throw(ctx, FZ_ERROR_FORMAT, "page %d: character U+%04X at chapter %d offset %d is U+%04X in its text",
                 (int)page, s.units[i], loc.chapter, at, ct->text[at]);
      for (int off = k > 0 ? ct->content[k - 1] + 1 : 0; off <= at; off++) {
        lr_glyph* g = &glyphs[glyph_count++];
        g->ch = ct->text[off];
        g->chapter = loc.chapter;
        g->offset = off;
        g->x0 = b.x0;
        g->y0 = b.y0;
        g->x1 = off == at ? b.x1 : b.x0; /* separators: an empty box where the next character starts */
        g->y1 = b.y1;
      }
    }
    if (rect_count > 0) {
      images = (float*)malloc((size_t)rect_count * 4 * sizeof *images);
      if (!images) fz_throw(ctx, FZ_ERROR_SYSTEM, "out of memory (image blocks)");
      memcpy(images, rects, (size_t)rect_count * 4 * sizeof *images);
    }
  }
  fz_always(ctx) {
    fz_drop_stext_page(ctx, stext);
    fz_drop_display_list(ctx, list);
    fz_free(ctx, rects);
    sink_drop(&s);
  }
  fz_catch(ctx) {
    free(glyphs);
    free(images);
    glyphs = NULL;
    images = NULL;
    status = lr_fail_caught(ctx, LR_E_INTERNAL, "lr_page_text_get");
  }
  lr_mutex_unlock(doc->mutex);
  if (status != LR_OK) return status;
  if (glyphs) lr_count(LR_COUNT_TEXT_BUFFERS, 1);
  if (images) lr_count(LR_COUNT_TEXT_BUFFERS, 1);
  out->count = glyph_count;
  out->glyphs = glyphs;
  out->image_block_count = images ? rect_count : 0;
  out->image_blocks = images;
  return LR_OK;
}

LR_API void lr_free_page_text(lr_page_text* text) {
  if (!text) return;
  if (text->glyphs) lr_count(LR_COUNT_TEXT_BUFFERS, -1);
  if (text->image_blocks) lr_count(LR_COUNT_TEXT_BUFFERS, -1);
  free(text->glyphs);
  free(text->image_blocks);
  memset(text, 0, sizeof *text);
}

/* Locks doc, checks `chapter` and fetches its text. On LR_OK the caller unlocks doc->mutex; otherwise it is
 * already unlocked. */
static lr_status lock_chapter_text(lr_doc* doc, int32_t chapter, const char* fn, chapter_text** out) {
  lr_mutex_lock(doc->mutex);
  lr_status laid = lr_doc_ensure_layout(doc);
  if (laid != LR_OK) {
    lr_mutex_unlock(doc->mutex);
    return laid;
  }
  if (chapter < 0 || chapter >= doc->chapter_count) {
    int count = doc->chapter_count;
    lr_mutex_unlock(doc->mutex);
    return lr_fail(LR_E_RANGE, "%s: chapter %d out of range [0, %d)", fn, (int)chapter, count);
  }
  fz_context* ctx = doc->ctx;
  chapter_text* ct = NULL;
  fz_var(ct);
  fz_try(ctx)
    ct = get_chapter_text(doc, chapter);
  fz_catch(ctx) {
    lr_status st = lr_fail_caught(ctx, LR_E_INTERNAL, fn);
    lr_mutex_unlock(doc->mutex);
    return st;
  }
  *out = ct;
  return LR_OK;
}

LR_API lr_status lr_chapter_length(lr_doc* doc, int32_t chapter, int32_t* out_len) {
  if (!doc || !out_len) return lr_fail(LR_E_ARG, "lr_chapter_length: doc and out_len must not be NULL");
  chapter_text* ct = NULL;
  lr_status status = lock_chapter_text(doc, chapter, "lr_chapter_length", &ct);
  if (status != LR_OK) return status;
  *out_len = ct->len;
  lr_mutex_unlock(doc->mutex);
  return LR_OK;
}

/* UTF-16 -> UTF-8 into `out` (room for 3 bytes per unit + NUL). Unpaired surrogates become U+FFFD. */
static void utf8_from_utf16(const uint16_t* in, int n, char* out) {
  unsigned char* o = (unsigned char*)out;
  for (int i = 0; i < n; i++) {
    uint32_t c = in[i];
    if (c >= 0xD800 && c <= 0xDBFF && i + 1 < n && in[i + 1] >= 0xDC00 && in[i + 1] <= 0xDFFF) {
      c = 0x10000 + ((c - 0xD800) << 10) + (in[++i] - 0xDC00u);
    } else if (c >= 0xD800 && c <= 0xDFFF) {
      c = 0xFFFD;
    }
    if (c < 0x80) {
      *o++ = (unsigned char)c;
    } else if (c < 0x800) {
      *o++ = (unsigned char)(0xC0 | (c >> 6));
      *o++ = (unsigned char)(0x80 | (c & 0x3F));
    } else if (c < 0x10000) {
      *o++ = (unsigned char)(0xE0 | (c >> 12));
      *o++ = (unsigned char)(0x80 | ((c >> 6) & 0x3F));
      *o++ = (unsigned char)(0x80 | (c & 0x3F));
    } else {
      *o++ = (unsigned char)(0xF0 | (c >> 18));
      *o++ = (unsigned char)(0x80 | ((c >> 12) & 0x3F));
      *o++ = (unsigned char)(0x80 | ((c >> 6) & 0x3F));
      *o++ = (unsigned char)(0x80 | (c & 0x3F));
    }
  }
  *o = '\0';
}

LR_API lr_status lr_chapter_text_range(lr_doc* doc, int32_t chapter, int32_t start, int32_t end, char** out_utf8) {
  if (!out_utf8) return lr_fail(LR_E_ARG, "lr_chapter_text_range: out_utf8 is NULL");
  *out_utf8 = NULL;
  if (!doc) return lr_fail(LR_E_ARG, "lr_chapter_text_range: doc is NULL");
  chapter_text* ct = NULL;
  lr_status status = lock_chapter_text(doc, chapter, "lr_chapter_text_range", &ct);
  if (status != LR_OK) return status;
  if (start < 0 || start > end || end > ct->len) {
    int len = ct->len;
    lr_mutex_unlock(doc->mutex);
    return lr_fail(LR_E_RANGE, "lr_chapter_text_range: [%d, %d) out of range for chapter %d of length %d",
                   (int)start, (int)end, (int)chapter, len);
  }
  /* A surrogate pair (2 units) needs 4 bytes, any other unit at most 3. */
  char* s = (char*)malloc((size_t)(end - start) * 3 + 1);
  if (s && end > start) utf8_from_utf16(ct->text + start, end - start, s);
  else if (s) s[0] = '\0';
  lr_mutex_unlock(doc->mutex);
  if (!s) return lr_fail(LR_E_OOM, "lr_chapter_text_range: out of memory");
  lr_count(LR_COUNT_TEXT_BUFFERS, 1);
  *out_utf8 = s;
  return LR_OK;
}

LR_API void lr_free_string(char* s) {
  if (!s) return;
  lr_count(LR_COUNT_TEXT_BUFFERS, -1);
  free(s);
}
