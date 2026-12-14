/* Internal declarations shared by libreader's .c files. Nothing here crosses the API boundary. */
#ifndef LR_INTERNAL_H
#define LR_INTERNAL_H

#include "libreader.h"

#include <mupdf/fitz.h>

/* ---------- platform (lr_platform.c) ---------- */
#ifdef _WIN32
#  define LR_THREAD_LOCAL __declspec(thread)
#else
#  define LR_THREAD_LOCAL _Thread_local
#endif

typedef struct lr_mutex lr_mutex; /* opaque, heap-allocated */
lr_mutex* lr_mutex_new(void);     /* NULL on allocation failure */
void      lr_mutex_free(lr_mutex* m);
void      lr_mutex_lock(lr_mutex* m);
void      lr_mutex_unlock(lr_mutex* m);

/* Process-wide mutex guarding the library state; created on first use, never destroyed. NULL only on OOM.
 * Lock order: global mutex -> render pool mutex. Never take the global mutex while holding a document mutex
 * or the pool mutex. */
lr_mutex* lr_global_mutex(void);

typedef struct lr_cond lr_cond;   /* condition variable, used with an lr_mutex */
lr_cond* lr_cond_new(void);       /* NULL on allocation failure */
void     lr_cond_free(lr_cond* c);
void     lr_cond_wait(lr_cond* c, lr_mutex* m);
void     lr_cond_signal(lr_cond* c);
void     lr_cond_broadcast(lr_cond* c);

typedef struct lr_thread lr_thread;
lr_thread* lr_thread_start(void (*fn)(void*), void* arg); /* NULL if the thread could not start */
void       lr_thread_join(lr_thread* t);                  /* waits, then frees t */

int     lr_cpu_count(void);
int64_t lr_atomic_add(volatile int64_t* p, int64_t delta); /* returns the new value */

/* ---------- live-allocation counters (lr_lib.c; read by the test API) ---------- */
/* The MuPDF block counters only move in test builds (LR_TEST_POST), which install a counting allocator. */
typedef enum {
  LR_COUNT_MUPDF_BLOCKS, LR_COUNT_MUPDF_FT_BLOCKS, LR_COUNT_PIXEL_BUFFERS, LR_COUNT_JOBS, LR_COUNT_DOCS,
  LR_COUNT_TEXT_BUFFERS, LR_COUNT_MAX
} lr_counter;
void lr_count(lr_counter which, int64_t delta);

/* ---------- Dart posting (lr_dart.c) ---------- */
/* Called by lr_init while holding the global mutex. NULL data is allowed (no async API then). */
lr_status lr_dart_init(void* dart_api_dl_data);
/* 1 when results can be posted (Dart API initialised, or a test hook installed). */
int lr_async_available(void);
/* Posts [request_id, status, width, height, stride, pixels_address]. Returns 0 if the message was not delivered
 * (the caller then still owns the pixels). */
int lr_post_tile_result(int64_t port, int64_t request_id, lr_status status, int32_t width, int32_t height,
                        int32_t stride, int64_t pixels_address);
#ifdef LR_TEST_POST
/* Runs the test's rendered hook (lr_test_api.h), if any. Called by a worker with no lock held. */
void lr_test_notify_rendered(int64_t request_id);
#endif

/* ---------- errors (lr_error.c) ---------- */
/* Stores a message for lr_last_error() on this thread and returns `status`. */
lr_status lr_fail(lr_status status, const char* fmt, ...);

/* Inside fz_catch: takes MuPDF's message (clearing its error state) and records "<what>: <message>". */
lr_status lr_fail_caught(fz_context* ctx, lr_status status, const char* what);

/* ---------- library state (lr_lib.c) ---------- */
/* A new context cloned from the base context, for one document. LR_E_ARG when lr_init has not run.
 * Every successful clone must be released with lr_release_cloned_context (keeps the base alive until then). */
lr_status lr_clone_base_context(fz_context** out);
void      lr_release_cloned_context(fz_context* clone);

/* ---------- render pool (lr_render.c) ---------- */
typedef struct lr_pool lr_pool;
/* Caller holds the global mutex. Starts one worker per context (the pool owns the contexts from now on and
 * releases them with lr_release_cloned_context). NULL on failure (the contexts are then still the caller's). */
lr_pool* lr_pool_start(fz_context** worker_ctxs, int count);
/* Caller holds the global mutex. Makes `pool` the one async requests go to (NULL = none). */
void     lr_pool_set_current(lr_pool* pool);
lr_pool* lr_pool_current(void); /* caller holds the global mutex */
/* Caller must NOT hold the global mutex. Joins the workers, posts LR_E_CANCELLED for every queued request,
 * releases the worker contexts and frees the pool. */
void     lr_pool_stop(lr_pool* pool);

/* ---------- documents (lr_doc.c) ---------- */
/* Display lists of recently rendered pages, per document (built with doc->ctx under doc->mutex). */
#define LR_LIST_CACHE_SIZE 8
/* The layout a never-laid-out reflowable document gets when a call needs one: 2:3, the shape of a cover. */
#define LR_DEFAULT_LAYOUT_WIDTH_PT 400.0f
#define LR_DEFAULT_LAYOUT_HEIGHT_PT 600.0f
#define LR_DEFAULT_LAYOUT_FONT_PT 12.0f
typedef struct {
  fz_display_list* list;    /* NULL = empty slot */
  int              page;
  fz_rect          bounds;  /* page bounds in points */
  float*           images;  /* image block rects (4 floats each, page points); valid when images_known */
  int              image_count;
  int              images_known;
  uint64_t         last_used;
} lr_cached_page;

typedef struct lr_text lr_text; /* lr_text.c */

struct lr_doc {
  fz_context*  ctx;        /* clone owned by this document; used only while holding `mutex` */
  lr_mutex*    mutex;      /* serialises every call on this document; may be held for long MuPDF work */
  /* Leaf lock, never held across MuPDF calls, so lr_render_tile_async (called on the UI isolate) never waits
   * for document work. Lock order: mutex -> state. */
  lr_mutex*    state;
  /* Guarded by `state`. Open holds one reference, every queued/running render job one more; the last release
   * destroys the document (possibly on a worker thread). */
  int          refs;
  /* Written holding BOTH `mutex` and `state` (so either lock suffices to read): set by lr_doc_close. */
  int          closed;
  /* Copy of page_count for the enqueue-time range check; written holding both locks, like `closed`. */
  int          published_pages;
  lr_cached_page cache[LR_LIST_CACHE_SIZE];
  uint64_t     cache_tick;
  fz_document* fz;
  lr_format    format;
  int          reflowable;
  int          has_text_layer;  /* -1 = not probed yet */
  /* Reflowable only: first global page of each chapter, chapter_count + 1 entries (last = page_count).
   * After a failed layout: NULL with chapter_count == page_count == 0. */
  int*         chapter_first_page;
  int          chapter_count;
  int          page_count;
  /* Reflowable only: 1 from open until the first layout attempt (lr_layout or the on-demand default layout). */
  int          never_laid_out;
  char*        path;      /* malloc'd copy of the opened path (reflowable text opens the file again) */
  lr_text*     text;      /* text state (lr_text.c); NULL until the first text call */
};

/* Caller holds doc->mutex. A reflowable document that has not been laid out yet is laid out at the default
 * cover size (LR_DEFAULT_LAYOUT_*), so calls that work straight after open (cover, chapter text, search,
 * outline) have a page table. Otherwise a no-op. Failure is the layout's. */
lr_status lr_doc_ensure_layout(lr_doc* doc);

/* Caller holds doc->mutex. LR_E_RANGE (with a message naming `fn`) unless 0 <= page < page_count. */
lr_status lr_doc_check_page(lr_doc* doc, int page, const char* fn);
/* Caller holds doc->mutex and has checked `page`. Its chapter and page within the chapter. */
void      lr_doc_locate(lr_doc* doc, int page, lr_location* out);

/* Image block rects (4 floats each, page points) of structured text, descending into structure blocks; appends to
 * *rects (fz_realloc'd on ctx). Throws. */
void lr_collect_image_blocks(fz_context* ctx, fz_stext_block* block, float** rects, int* count, int* cap);

/* ---------- text (lr_text.c) ---------- */
/* Forgets what depends on the current layout. Caller holds doc->mutex (or is the only user). */
void lr_text_forget_layout(lr_doc* doc);
/* Frees all text state. Caller is the only user of doc. */
void lr_text_free(lr_doc* doc);

/* 1 for the code points chapter text treats as whitespace (they become separators, never content). */
int lr_text_is_space(int c);

/* A chapter's text (see lr_text.c): UTF-16 `text`, and content[k] = offset in text of the k-th drawn unit. */
typedef struct {
  const uint16_t* text;
  int             len;
  const int*      content;
  int             count;
  int             owned;   /* built for this view (not cached); lr_text_chapter_drop frees it */
} lr_chapter_view;
/* Caller holds doc->mutex; 0 <= chapter < doc->chapter_count. The cached text if there is one, else a copy built now
 * WITHOUT entering the cache (so a whole-book scan keeps the reader's chapters). Valid until the next text call on
 * doc; release with lr_text_chapter_drop. Throws. */
void lr_text_chapter(lr_doc* doc, int chapter, lr_chapter_view* out);
void lr_text_chapter_drop(lr_doc* doc, lr_chapter_view* view);
/* Caller holds doc->mutex; reflowable only. The reference-layout instance chapter text comes from. Throws. */
fz_document* lr_text_reference(lr_doc* doc);
/* Caller holds doc->mutex. Chapter-text offset of the first character of `chapter` drawn at or below `y` on page
 * `page` of the chapter in `src` (reflowable: the reference instance; fixed layout: doc->fz, where `chapter` is the
 * page and `page` is ignored). When nothing is drawn at or below `y` there: the length of the chapter text up to the
 * end of that page (the chapter length on its last page). Throws. */
int lr_text_offset_at(lr_doc* doc, fz_document* src, int chapter, int page, float y);
/* Reflowable: the chapter-text length before each of pages 0..pages-1 of `chapter` in `src`, and whether any
 * content precedes it, in one walk (pages-1 pages extracted). Throws. */
void lr_text_page_prefixes(lr_doc* doc, fz_document* src, int chapter, int pages, int* len, unsigned char* started);
/* Reflowable: lr_text_offset_at for each of the `n` ascending `ys` on `page`, given the page's prefix (from
 * lr_text_page_prefixes), in one extraction of the page. Throws. */
void lr_text_offsets_in_page(lr_doc* doc, fz_document* src, int chapter, int page, const float* ys, int n,
                             int prefix_len, int prefix_started, int* out);

/* Takes a reference for a render job of `page`: LR_E_ARG if the document is closed, LR_E_RANGE if the page is
 * outside the current layout. Takes only doc->state, so it never waits for MuPDF work. */
lr_status lr_doc_retain_page(lr_doc* doc, int page);
/* Drops a reference; destroys the document when it was the last. Caller does NOT hold doc->mutex. */
void      lr_doc_release(lr_doc* doc);

/* Caller holds doc->mutex and has checked `page`. Returns (via out params) a new reference to the page's display
 * list, the page bounds and, when want_images, a malloc'd copy of the image block rects (NULL when none).
 * Throws MuPDF errors (call inside fz_try on doc->ctx). */
void lr_doc_page_list(lr_doc* doc, int page, int want_images, fz_display_list** out_list, fz_rect* out_bounds,
                      float** out_images, int* out_image_count);

/* Reader fonts (lr_fonts.c). install: on the new base context, before it is cloned. release: drops every registered
 * font; called with the base context just before it is dropped (caller holds the global mutex). */
void lr_fonts_install(fz_context* base);
void lr_fonts_release(fz_context* ctx);

#endif
