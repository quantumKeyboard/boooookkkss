/*
 * Documents: open/close/info, layout, page <-> location mapping.
 *
 * Every lr_doc owns a cloned fz_context and a mutex; every call locks the document and uses only doc->ctx,
 * so a context is never used by two threads at once (MuPDF documents are not thread-safe).
 *
 * Page numbers are 0-based and global across chapters for the current layout.
 *  - Fixed-layout documents (PDF, XPS, CBZ, images): chapter == page, page_in_chapter == 0,
 *    chapter_count == page_count (MuPDF itself reports a single chapter for these).
 *  - Reflowable documents (EPUB, MOBI, FB2, TXT): MuPDF chapters; `chapter_first_page` caches the first
 *    global page of each chapter and is rebuilt by every lr_layout.
 */
#include "lr_internal.h"

#include <math.h>
#include <stdlib.h>
#include <string.h>

/* has_text_layer looks at most at this many leading pages; any non-space character means "has text". */
#define LR_TEXT_PROBE_PAGES 8

/* Maps MuPDF's FZ_META_FORMAT string to lr_format. */
static lr_format format_from_mupdf(const char* f) {
  static const struct { const char* name; lr_format fmt; } exact[] = {
    {"EPUB", LR_FMT_EPUB}, {"MOBI", LR_FMT_MOBI}, {"FictionBook2", LR_FMT_FB2}, {"XPS", LR_FMT_XPS},
    {"Text", LR_FMT_TXT},
    /* The CBZ handler reports its archive type (fz_archive_format). */
    {"zip", LR_FMT_CBZ}, {"tar", LR_FMT_CBZ}, {"libarchive", LR_FMT_CBZ},
    /* The image handler reports the image type ("Image" when generic). */
    {"Image", LR_FMT_IMAGE}, {"TIFF", LR_FMT_IMAGE}, {"PNM", LR_FMT_IMAGE}, {"JBIG2", LR_FMT_IMAGE},
    {"BMP", LR_FMT_IMAGE},
  };
  if (strncmp(f, "PDF", 3) == 0) return LR_FMT_PDF; /* "PDF 1.7" */
  for (size_t i = 0; i < sizeof exact / sizeof exact[0]; i++)
    if (strcmp(f, exact[i].name) == 0) return exact[i].fmt;
  return LR_FMT_UNKNOWN; /* e.g. HTML5, XHTML, SVG: not formats libreader supports */
}

/* After a failed layout MuPDF may already hold the new layout: forget the old table so no call maps pages
 * against it (every page/location call returns LR_E_RANGE until a later lr_layout succeeds). */
static void forget_page_table(lr_doc* doc) {
  fz_free(doc->ctx, doc->chapter_first_page);
  doc->chapter_first_page = NULL;
  doc->chapter_count = 0;
  doc->page_count = 0;
}

/* Rebuilds chapter/page counts for the current layout. Caller holds doc->mutex. */
static lr_status load_page_table(lr_doc* doc, const char* what) {
  fz_context* ctx = doc->ctx;
  int* first = NULL;
  int chapters = 0, pages = 0;
  fz_var(first);
  fz_var(chapters);
  fz_var(pages);
  fz_try(ctx) {
    if (doc->reflowable) {
      chapters = fz_count_chapters(ctx, doc->fz);
      first = fz_malloc_array(ctx, (size_t)chapters + 1, int);
      for (int c = 0; c < chapters; c++) {
        first[c] = pages;
        pages += fz_count_chapter_pages(ctx, doc->fz, c);
      }
      first[chapters] = pages;
    } else {
      pages = fz_count_pages(ctx, doc->fz);
      chapters = pages;
    }
  }
  fz_catch(ctx) {
    fz_free(ctx, first);
    forget_page_table(doc);
    return lr_fail_caught(ctx, LR_E_INTERNAL, what);
  }
  fz_free(ctx, doc->chapter_first_page);
  doc->chapter_first_page = first;
  doc->chapter_count = chapters;
  doc->page_count = pages;
  return LR_OK;
}

static void destroy_doc(lr_doc* doc) {
  fz_context* ctx = doc->ctx;
  fz_try(ctx)
    fz_drop_document(ctx, doc->fz);
  fz_catch(ctx)
    fz_convert_error(ctx, NULL); /* nothing useful to report from a close */
  fz_free(ctx, doc->chapter_first_page);
  lr_release_cloned_context(ctx);
  lr_mutex_free(doc->mutex);
  free(doc);
}

LR_API lr_status lr_doc_open(const char* utf8_path, lr_doc** out_doc) {
  if (!out_doc) return lr_fail(LR_E_ARG, "lr_doc_open: out_doc is NULL");
  *out_doc = NULL;
  if (!utf8_path || !utf8_path[0]) return lr_fail(LR_E_ARG, "lr_doc_open: path is NULL or empty");

  fz_context* ctx = NULL;
  lr_status status = lr_clone_base_context(&ctx);
  if (status != LR_OK) return status;

  lr_doc* doc = (lr_doc*)calloc(1, sizeof *doc);
  lr_mutex* mutex = lr_mutex_new();
  if (!doc || !mutex) {
    free(doc);
    lr_mutex_free(mutex);
    lr_release_cloned_context(ctx);
    return lr_fail(LR_E_OOM, "lr_doc_open: out of memory");
  }
  doc->ctx = ctx;
  doc->mutex = mutex;
  doc->has_text_layer = -1;

  char format[64] = "";
  int needs_password = 0;
  fz_var(needs_password);
  fz_try(ctx) {
    doc->fz = fz_open_document(ctx, utf8_path);
    needs_password = fz_needs_password(ctx, doc->fz);
    if (!needs_password) {
      /* Per-document styling (publisher CSS on, no user CSS) instead of MuPDF's deprecated global CSS. */
      fz_style_document(ctx, doc->fz, 1, NULL);
      fz_lookup_metadata(ctx, doc->fz, FZ_META_FORMAT, format, sizeof format);
      doc->reflowable = fz_is_document_reflowable(ctx, doc->fz);
    }
  }
  fz_catch(ctx) {
    status = lr_fail_caught(ctx, LR_E_OPEN, "cannot open document");
  }

  if (status == LR_OK && needs_password)
    status = lr_fail(LR_E_PASSWORD, "document is encrypted and needs a password");
  if (status == LR_OK && (doc->format = format_from_mupdf(format)) == LR_FMT_UNKNOWN)
    status = lr_fail(LR_E_OPEN, "unsupported document format '%s'", format);
  /* Count pages now, so a damaged file fails here and not on first use. */
  if (status == LR_OK && load_page_table(doc, "cannot open document") != LR_OK)
    status = LR_E_OPEN;
  if (status == LR_OK && doc->page_count <= 0)
    status = lr_fail(LR_E_OPEN, "cannot open document: it has no pages");

  if (status != LR_OK) {
    destroy_doc(doc);
    return status;
  }
  *out_doc = doc;
  return LR_OK;
}

LR_API void lr_doc_close(lr_doc* doc) {
  if (!doc) return;
  /* Waits for a call already running on another thread. It cannot protect calls that start after close:
   * the caller must not use the document concurrently with (or after) lr_doc_close. */
  lr_mutex_lock(doc->mutex);
  lr_mutex_unlock(doc->mutex);
  destroy_doc(doc);
}

/* True if the structured-text blocks contain any non-whitespace character. With default options MuPDF
 * produces no structure blocks, so only top-level text blocks need visiting. */
static int blocks_have_text(fz_stext_block* block) {
  for (; block; block = block->next) {
    if (block->type != FZ_STEXT_BLOCK_TEXT) continue;
    for (fz_stext_line* line = block->u.t.first_line; line; line = line->next)
      for (fz_stext_char* ch = line->first_char; ch; ch = ch->next)
        if (ch->c > ' ' && ch->c != 0xA0) return 1;
  }
  return 0;
}

/* Caller holds doc->mutex. A page that fails to load counts as "no text" (damaged files still report info). */
static int probe_text_layer(lr_doc* doc) {
  fz_context* ctx = doc->ctx;
  int n = doc->page_count < LR_TEXT_PROBE_PAGES ? doc->page_count : LR_TEXT_PROBE_PAGES;
  for (int i = 0; i < n; i++) {
    fz_page* page = NULL;
    fz_stext_page* text = NULL;
    int found = 0;
    fz_var(page);
    fz_var(text);
    fz_var(found);
    fz_try(ctx) {
      page = fz_load_page(ctx, doc->fz, i);
      text = fz_new_stext_page_from_page(ctx, page, NULL);
      found = blocks_have_text(text->first_block);
    }
    fz_always(ctx) {
      fz_drop_stext_page(ctx, text);
      fz_drop_page(ctx, page);
    }
    fz_catch(ctx) {
      fz_convert_error(ctx, NULL);
    }
    if (found) return 1;
  }
  return 0;
}

/* Copies a metadata value into a malloc'd string; NULL when absent or empty. Caller holds doc->mutex. */
static char* lookup_metadata(lr_doc* doc, const char* key) {
  fz_context* ctx = doc->ctx;
  char small[256];
  char* result = NULL;
  int size = -1;
  fz_var(result);
  fz_var(size);
  fz_try(ctx) {
    size = fz_lookup_metadata(ctx, doc->fz, key, small, sizeof small);
    if (size > 1) {
      result = (char*)malloc((size_t)size);
      if (result && (size_t)size <= sizeof small)
        memcpy(result, small, (size_t)size);
      else if (result)
        fz_lookup_metadata(ctx, doc->fz, key, result, (size_t)size);
    }
  }
  fz_catch(ctx) {
    fz_convert_error(ctx, NULL);
    free(result);
    result = NULL;
  }
  return result;
}

LR_API lr_status lr_doc_info_get(lr_doc* doc, lr_doc_info* out_info) {
  if (!out_info) return lr_fail(LR_E_ARG, "lr_doc_info_get: out_info is NULL");
  memset(out_info, 0, sizeof *out_info);
  if (!doc) return lr_fail(LR_E_ARG, "lr_doc_info_get: doc is NULL");

  lr_mutex_lock(doc->mutex);
  if (doc->has_text_layer < 0) doc->has_text_layer = probe_text_layer(doc);
  out_info->format = doc->format;
  out_info->reflowable = doc->reflowable;
  out_info->chapter_count = doc->chapter_count;
  out_info->page_count = doc->page_count;
  out_info->has_text_layer = doc->has_text_layer;
  out_info->title = lookup_metadata(doc, FZ_META_INFO_TITLE);
  out_info->author = lookup_metadata(doc, FZ_META_INFO_AUTHOR);
  lr_mutex_unlock(doc->mutex);
  return LR_OK;
}

LR_API void lr_free_doc_info(lr_doc_info* info) {
  if (!info) return;
  free(info->title);
  free(info->author);
  info->title = NULL;
  info->author = NULL;
}

static int positive_finite(float v) { return isfinite(v) && v > 0.0f; }

LR_API lr_status lr_layout(lr_doc* doc, const lr_layout_params* params, int32_t* out_page_count) {
  if (!doc || !params) return lr_fail(LR_E_ARG, "lr_layout: doc and params must not be NULL");
  if (!positive_finite(params->page_width_pt) || !positive_finite(params->page_height_pt) ||
      !positive_finite(params->font_size_pt))
    return lr_fail(LR_E_ARG, "lr_layout: page size and font size must be finite and > 0 (got %gx%g, %g)",
                   params->page_width_pt, params->page_height_pt, params->font_size_pt);

  lr_status status = LR_OK;
  lr_mutex_lock(doc->mutex);
  if (doc->reflowable) {
    fz_context* ctx = doc->ctx;
    fz_try(ctx) {
      fz_style_document(ctx, doc->fz, 1, params->user_css);
      fz_layout_document(ctx, doc->fz, params->page_width_pt, params->page_height_pt, params->font_size_pt);
    }
    fz_catch(ctx) {
      forget_page_table(doc);
      status = lr_fail_caught(ctx, LR_E_INTERNAL, "lr_layout");
    }
    /* MuPDF lays out lazily: counting pages is where the real work (and most errors) happen. */
    if (status == LR_OK) status = load_page_table(doc, "lr_layout");
  }
  if (status == LR_OK && out_page_count) *out_page_count = doc->page_count;
  lr_mutex_unlock(doc->mutex);
  return status;
}

/* Caller holds doc->mutex. */
static lr_status check_page(lr_doc* doc, int32_t page, const char* fn) {
  if (page < 0 || page >= doc->page_count)
    return lr_fail(LR_E_RANGE, "%s: page %d out of range [0, %d)", fn, (int)page, doc->page_count);
  return LR_OK;
}

LR_API lr_status lr_page_to_location(lr_doc* doc, int32_t page, lr_location* out) {
  if (!doc || !out) return lr_fail(LR_E_ARG, "lr_page_to_location: doc and out must not be NULL");
  lr_mutex_lock(doc->mutex);
  lr_status status = check_page(doc, page, "lr_page_to_location");
  if (status == LR_OK) {
    if (!doc->reflowable) {
      out->chapter = page;
      out->page_in_chapter = 0;
    } else {
      /* Largest chapter whose first page is <= page; empty chapters share their successor's first page. */
      const int* first = doc->chapter_first_page;
      int lo = 0, hi = doc->chapter_count - 1;
      while (lo < hi) {
        int mid = lo + (hi - lo + 1) / 2;
        if (first[mid] <= page) lo = mid; else hi = mid - 1;
      }
      out->chapter = lo;
      out->page_in_chapter = page - first[lo];
    }
  }
  lr_mutex_unlock(doc->mutex);
  return status;
}

LR_API lr_status lr_location_to_page(lr_doc* doc, lr_location loc, int32_t* out_page) {
  if (!doc || !out_page) return lr_fail(LR_E_ARG, "lr_location_to_page: doc and out_page must not be NULL");
  lr_status status = LR_OK;
  lr_mutex_lock(doc->mutex);
  if (loc.chapter < 0 || loc.chapter >= doc->chapter_count) {
    status = lr_fail(LR_E_RANGE, "lr_location_to_page: chapter %d out of range [0, %d)",
                     (int)loc.chapter, doc->chapter_count);
  } else {
    int first = doc->reflowable ? doc->chapter_first_page[loc.chapter] : loc.chapter;
    int pages = doc->reflowable ? doc->chapter_first_page[loc.chapter + 1] - first : 1;
    if (loc.page_in_chapter < 0 || loc.page_in_chapter >= pages)
      status = lr_fail(LR_E_RANGE, "lr_location_to_page: page_in_chapter %d out of range [0, %d) in chapter %d",
                       (int)loc.page_in_chapter, pages, (int)loc.chapter);
    else
      *out_page = first + loc.page_in_chapter;
  }
  lr_mutex_unlock(doc->mutex);
  return status;
}

LR_API lr_status lr_page_size(lr_doc* doc, int32_t page, float* out_w_pt, float* out_h_pt) {
  if (!doc || !out_w_pt || !out_h_pt) return lr_fail(LR_E_ARG, "lr_page_size: NULL argument");
  lr_mutex_lock(doc->mutex);
  lr_status status = check_page(doc, page, "lr_page_size");
  if (status == LR_OK) {
    fz_context* ctx = doc->ctx;
    fz_page* fzpage = NULL;
    fz_rect bounds = fz_empty_rect;
    fz_var(fzpage);
    fz_var(bounds);
    fz_try(ctx) {
      fzpage = fz_load_page(ctx, doc->fz, page);
      bounds = fz_bound_page(ctx, fzpage);
    }
    fz_always(ctx) {
      fz_drop_page(ctx, fzpage);
    }
    fz_catch(ctx) {
      status = lr_fail_caught(ctx, LR_E_INTERNAL, "lr_page_size");
    }
    if (status == LR_OK) {
      *out_w_pt = bounds.x1 - bounds.x0;
      *out_h_pt = bounds.y1 - bounds.y0;
    }
  }
  lr_mutex_unlock(doc->mutex);
  return status;
}
