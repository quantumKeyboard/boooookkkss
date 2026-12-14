/*
 * Rendering: the worker pool, async tiles, cancellation, pixel buffers, covers.
 *
 * Every accepted lr_render_tile_async (returned LR_OK) posts exactly one message; a refused one posts nothing.
 *
 * A worker takes a job from the FIFO queue, then:
 *  1. under doc->mutex: checks the document is open and the page exists for the current layout, and takes a
 *     reference to the page's cached display list (built once per page and layout, see lr_doc_page_list);
 *  2. without any lock: rasterises the tile from the display list on its own cloned context (display lists are
 *     read-only and shareable), so tiles of one document render in parallel;
 *  3. posts the result. A job is cancelled by lr_cancel (queued or running: the MuPDF cookie aborts a running
 *     render), by lr_doc_close, or by lr_shutdown; the decision is final when the worker removes the job from its
 *     `active` slot, so a cancel before completion always yields LR_E_CANCELLED.
 *
 * Locks: global -> pool mutex; the pool mutex is never held while taking a document mutex, calling MuPDF or
 * posting. lr_render_tile_async and lr_cancel never take doc->mutex (only the leaf doc->state), so they never wait
 * for document work. Jobs hold a document reference, so lr_doc_close never frees a document a worker is using.
 *
 * Pixels: RGBA8888 premultiplied, malloc'd here and released by lr_free_pixels (or by libreader if a post fails).
 * background_rgba is 0xRRGGBBAA, not premultiplied. The page is drawn on transparency, then (invert_text) every
 * pixel outside image blocks has its colour inverted, then the result is composited over the background — so
 * the background itself is never inverted: pass the dark theme colour directly.
 */
#include "lr_internal.h"
#include "lr_test_api.h"

#include <math.h>
#include <stdlib.h>
#include <string.h>

#define LR_MAX_TILE_DIM 8192

/* lr_render_cover looks this many pages in for one that is not blank. */
#define LR_COVER_PAGES 4

typedef struct lr_job {
  struct lr_job*  next;
  lr_doc*         doc;        /* holds a document reference */
  lr_tile_request req;
  int64_t         id;
  int64_t         port;
  int             cancelled;  /* guarded by the pool mutex */
  fz_cookie       cookie;     /* abort is set by lr_cancel while the job runs (MuPDF's cancellation protocol) */
} lr_job;

typedef struct {
  lr_pool*    pool;
  fz_context* ctx;
  lr_thread*  thread;
  lr_job*     active;  /* guarded by the pool mutex */
} lr_worker;

struct lr_pool {
  lr_mutex*  mutex;
  lr_cond*   wake;
  lr_job*    head;
  lr_job*    tail;
  int        stopping;
  int        count;
  lr_worker* workers;
};

/* Guarded by the global mutex. */
static lr_pool* g_pool;

void lr_pool_set_current(lr_pool* pool) { g_pool = pool; }
lr_pool* lr_pool_current(void) { return g_pool; }

#ifdef LR_TEST_POST
LR_API int lr_test_pool_attached(void) {
  lr_mutex* gm = lr_global_mutex();
  lr_mutex_lock(gm);
  int attached = g_pool != NULL;
  lr_mutex_unlock(gm);
  return attached;
}
#endif

/* ---------- pixels ---------- */

static unsigned char* alloc_pixels(int32_t w, int32_t h) {
  unsigned char* p = (unsigned char*)malloc((size_t)w * (size_t)h * 4);
  if (p) lr_count(LR_COUNT_PIXEL_BUFFERS, 1);
  return p;
}

static void free_pixels(unsigned char* p) {
  if (!p) return;
  free(p);
  lr_count(LR_COUNT_PIXEL_BUFFERS, -1);
}

LR_API void lr_free_pixels(int64_t pixels_address) { free_pixels((unsigned char*)(intptr_t)pixels_address); }

/* Inverts premultiplied colour (c' = a - c) for every pixel of the tile outside the image rects. */
static void invert_outside_images(unsigned char* px, int32_t w, int32_t h, const float* images, int image_count,
                                  fz_rect bounds, float scale, int32_t tile_x, int32_t tile_y) {
  unsigned char* keep = NULL;
  if (image_count > 0) keep = (unsigned char*)calloc((size_t)w * (size_t)h, 1);
  for (int i = 0; keep && i < image_count; i++) {
    const float* r = images + 4 * i;
    /* Tile space, clamped in float before converting (scale is unbounded). */
    float fx0 = fmaxf(0.0f, floorf((r[0] - bounds.x0) * scale - (float)tile_x));
    float fy0 = fmaxf(0.0f, floorf((r[1] - bounds.y0) * scale - (float)tile_y));
    float fx1 = fminf((float)w, ceilf((r[2] - bounds.x0) * scale - (float)tile_x));
    float fy1 = fminf((float)h, ceilf((r[3] - bounds.y0) * scale - (float)tile_y));
    if (!(fx1 > fx0 && fy1 > fy0)) continue; /* outside the tile (or NaN) */
    int x0 = (int)fx0, y0 = (int)fy0, x1 = (int)fx1, y1 = (int)fy1;
    for (int y = y0; y < y1; y++) memset(keep + (size_t)y * w + x0, 1, (size_t)(x1 - x0));
  }
  /* Without the mask (no images, or no memory for it) everything is inverted. */
  for (size_t i = 0, n = (size_t)w * (size_t)h; i < n; i++) {
    if (keep && keep[i]) continue;
    unsigned char* p = px + 4 * i;
    unsigned char a = p[3];
    p[0] = (unsigned char)(a - p[0]);
    p[1] = (unsigned char)(a - p[1]);
    p[2] = (unsigned char)(a - p[2]);
  }
  free(keep);
}

/* 1 when every pixel of an opaque RGBA image is (near) white. */
static int is_blank(const unsigned char* px, size_t pixel_count) {
  for (size_t i = 0; i < pixel_count; i++)
    if (px[4 * i] < 248 || px[4 * i + 1] < 248 || px[4 * i + 2] < 248) return 0;
  return 1;
}

/* out = src + bg * (1 - src_alpha), all premultiplied; bg is 0xRRGGBBAA straight alpha. */
static void composite_over_background(unsigned char* px, size_t pixel_count, uint32_t rgba) {
  unsigned int ba = rgba & 0xFF;
  if (ba == 0) return;
  unsigned int br = ((rgba >> 24) & 0xFF) * ba / 255;
  unsigned int bg = ((rgba >> 16) & 0xFF) * ba / 255;
  unsigned int bb = ((rgba >> 8) & 0xFF) * ba / 255;
  for (size_t i = 0; i < pixel_count; i++) {
    unsigned char* p = px + 4 * i;
    unsigned int rest = 255u - p[3];
    if (rest == 0) continue;
    p[0] = (unsigned char)(p[0] + (br * rest + 127) / 255);
    p[1] = (unsigned char)(p[1] + (bg * rest + 127) / 255);
    p[2] = (unsigned char)(p[2] + (bb * rest + 127) / 255);
    p[3] = (unsigned char)(p[3] + (ba * rest + 127) / 255);
  }
}

/* Rasterises device-pixel rect (x, y, w, h) of `list` at `scale` into `samples` (w*h*4 bytes). Throws. */
static void rasterise(fz_context* ctx, fz_display_list* list, fz_rect bounds, float scale, int32_t x, int32_t y,
                      int32_t w, int32_t h, unsigned char* samples, fz_cookie* cookie) {
  fz_pixmap* pix = NULL;
  fz_device* dev = NULL;
  fz_var(pix);
  fz_var(dev);
  fz_try(ctx) {
    fz_irect area = {x, y, x + w, y + h};
    pix = fz_new_pixmap_with_bbox_and_data(ctx, fz_device_rgb(ctx), area, NULL, 1, samples);
    fz_clear_pixmap(ctx, pix); /* transparent */
    fz_matrix ctm = fz_pre_translate(fz_scale(scale, scale), -bounds.x0, -bounds.y0);
    dev = fz_new_draw_device(ctx, fz_identity, pix);
    fz_run_display_list(ctx, list, dev, ctm, fz_rect_from_irect(area), cookie);
    fz_close_device(ctx, dev);
  }
  fz_always(ctx) {
    fz_drop_device(ctx, dev);
    fz_drop_pixmap(ctx, pix); /* does not free `samples` */
  }
  fz_catch(ctx)
    fz_rethrow(ctx);
}

/* ---------- jobs ---------- */

static int job_cancelled(lr_pool* pool, lr_job* job) {
  lr_mutex_lock(pool->mutex);
  int c = job->cancelled;
  lr_mutex_unlock(pool->mutex);
  return c;
}

typedef struct {
  lr_status      status;
  unsigned char* pixels;
} job_result;

/* Steps 1 and 2 of the header comment. On a non-OK status `pixels` is NULL. */
static job_result run_job(lr_pool* pool, fz_context* ctx, lr_job* job) {
  job_result res = {LR_OK, NULL};
  if (job_cancelled(pool, job)) return (job_result){LR_E_CANCELLED, NULL};

  const lr_tile_request* req = &job->req;
  lr_doc* doc = job->doc;
  fz_display_list* list = NULL;
  fz_rect bounds = fz_empty_rect;
  float* images = NULL;
  int image_count = 0;

  lr_mutex_lock(doc->mutex);
  if (doc->closed) {
    res.status = LR_E_CANCELLED;
  } else if (req->page < 0 || req->page >= doc->page_count) {
    res.status = LR_E_RANGE; /* the layout changed after the request was queued */
  } else {
    fz_context* dctx = doc->ctx;
    fz_var(list);
    fz_try(dctx)
      lr_doc_page_list(doc, req->page, req->invert_text != 0, &list, &bounds, &images, &image_count);
    fz_catch(dctx) {
      fz_convert_error(dctx, NULL);
      res.status = LR_E_RENDER;
    }
  }
  lr_mutex_unlock(doc->mutex);
  if (res.status != LR_OK) return res;

  res.pixels = alloc_pixels(req->w, req->h);
  if (!res.pixels) res.status = LR_E_OOM;
  if (res.status == LR_OK && job_cancelled(pool, job)) res.status = LR_E_CANCELLED;
  if (res.status == LR_OK) {
    fz_try(ctx)
      rasterise(ctx, list, bounds, req->scale, req->x, req->y, req->w, req->h, res.pixels, &job->cookie);
    fz_catch(ctx) {
      fz_convert_error(ctx, NULL);
      res.status = LR_E_RENDER;
    }
#ifdef LR_TEST_POST
    if (res.status == LR_OK) lr_test_notify_rendered(job->id);
#endif
    /* The cookie only cuts the render short; the flag (read under the pool mutex) decides. */
    if (job_cancelled(pool, job)) res.status = LR_E_CANCELLED;
    if (res.status == LR_OK) {
      if (req->invert_text)
        invert_outside_images(res.pixels, req->w, req->h, images, image_count, bounds, req->scale, req->x, req->y);
      composite_over_background(res.pixels, (size_t)req->w * (size_t)req->h, req->background_rgba);
    }
  }
  fz_drop_display_list(ctx, list);
  free(images);
  if (res.status != LR_OK) {
    free_pixels(res.pixels);
    res.pixels = NULL;
  }
  return res;
}

/* Posts the job's result, frees what the post did not take over, releases the document and frees the job. */
static void finish_job(lr_job* job, job_result res) {
  int32_t w = res.pixels ? job->req.w : 0;
  int32_t h = res.pixels ? job->req.h : 0;
  int64_t address = (int64_t)(intptr_t)res.pixels;
  if (!lr_post_tile_result(job->port, job->id, res.status, w, h, w * 4, address)) free_pixels(res.pixels);
  lr_doc_release(job->doc);
  free(job);
  lr_count(LR_COUNT_JOBS, -1);
}

static void worker_main(void* arg) {
  lr_worker* self = (lr_worker*)arg;
  lr_pool* pool = self->pool;
  for (;;) {
    lr_mutex_lock(pool->mutex);
    while (!pool->stopping && !pool->head) lr_cond_wait(pool->wake, pool->mutex);
    if (pool->stopping) {
      lr_mutex_unlock(pool->mutex);
      return;
    }
    lr_job* job = pool->head;
    pool->head = job->next;
    if (!pool->head) pool->tail = NULL;
    job->next = NULL;
    self->active = job;
    lr_mutex_unlock(pool->mutex);

    job_result res = run_job(pool, self->ctx, job);

    lr_mutex_lock(pool->mutex);
    self->active = NULL; /* from here on lr_cancel no longer sees the job: the outcome is final */
    int cancelled = job->cancelled;
    lr_mutex_unlock(pool->mutex);
    if (cancelled && res.status != LR_E_CANCELLED) {
      free_pixels(res.pixels);
      res.pixels = NULL;
      res.status = LR_E_CANCELLED;
    }
    finish_job(job, res);
  }
}

/* ---------- pool lifecycle ---------- */

static void free_pool(lr_pool* pool) {
  lr_cond_free(pool->wake);
  lr_mutex_free(pool->mutex);
  free(pool->workers);
  free(pool);
}

lr_pool* lr_pool_start(fz_context** worker_ctxs, int count) {
  lr_pool* pool = (lr_pool*)calloc(1, sizeof *pool);
  if (!pool) return NULL;
  pool->mutex = lr_mutex_new();
  pool->wake = lr_cond_new();
  pool->workers = (lr_worker*)calloc((size_t)count, sizeof *pool->workers);
  if (!pool->mutex || !pool->wake || !pool->workers) {
    free_pool(pool);
    return NULL;
  }
  pool->count = count;
  for (int i = 0; i < count; i++) {
    pool->workers[i].pool = pool;
    pool->workers[i].ctx = worker_ctxs[i];
  }
  int started = 0;
  while (started < count && (pool->workers[started].thread = lr_thread_start(worker_main, &pool->workers[started])))
    started++;
  if (started < count) {
    lr_mutex_lock(pool->mutex);
    pool->stopping = 1;
    lr_cond_broadcast(pool->wake);
    lr_mutex_unlock(pool->mutex);
    for (int i = 0; i < started; i++) lr_thread_join(pool->workers[i].thread);
    free_pool(pool); /* the contexts go back to the caller */
    return NULL;
  }
  return pool;
}

void lr_pool_stop(lr_pool* pool) {
  lr_mutex_lock(pool->mutex);
  pool->stopping = 1;
  for (int i = 0; i < pool->count; i++) /* running jobs finish quickly, as cancelled */
    if (pool->workers[i].active) {
      pool->workers[i].active->cancelled = 1;
      pool->workers[i].active->cookie.abort = 1;
    }
  lr_cond_broadcast(pool->wake);
  lr_mutex_unlock(pool->mutex);

  for (int i = 0; i < pool->count; i++) lr_thread_join(pool->workers[i].thread);

  /* No worker is left: the queue is ours. */
  lr_job* job = pool->head;
  pool->head = pool->tail = NULL;
  while (job) {
    lr_job* next = job->next;
    finish_job(job, (job_result){LR_E_CANCELLED, NULL});
    job = next;
  }
  for (int i = 0; i < pool->count; i++) lr_release_cloned_context(pool->workers[i].ctx);
  free_pool(pool);
}

/* ---------- API ---------- */

static int positive_finite(float v) { return isfinite(v) && v > 0.0f; }

LR_API lr_status lr_render_tile_async(lr_doc* doc, const lr_tile_request* req, int64_t request_id,
                                      int64_t dart_port) {
  if (!doc || !req) return lr_fail(LR_E_ARG, "lr_render_tile_async: doc and req must not be NULL");
  if (!positive_finite(req->scale))
    return lr_fail(LR_E_ARG, "lr_render_tile_async: scale must be finite and > 0 (got %g)", req->scale);
  if (req->w <= 0 || req->h <= 0 || req->w > LR_MAX_TILE_DIM || req->h > LR_MAX_TILE_DIM)
    return lr_fail(LR_E_ARG, "lr_render_tile_async: tile size %dx%d must be within 1..%d", (int)req->w,
                   (int)req->h, LR_MAX_TILE_DIM);
  if ((int64_t)req->x + req->w > INT32_MAX || (int64_t)req->y + req->h > INT32_MAX)
    return lr_fail(LR_E_ARG, "lr_render_tile_async: tile rect overflows");
  if (!lr_async_available())
    return lr_fail(LR_E_ARG, "lr_render_tile_async: lr_init was not given Dart API DL data");

  /* Never takes doc->mutex (held during long MuPDF work): this is called on the UI isolate. The worker re-checks
   * the page under doc->mutex, since a re-layout may come in between. */
  lr_job* job = (lr_job*)calloc(1, sizeof *job);
  if (!job) return lr_fail(LR_E_OOM, "lr_render_tile_async: out of memory");
  lr_status status = lr_doc_retain_page(doc, req->page);
  if (status != LR_OK) {
    free(job);
    return status;
  }
  job->doc = doc;
  job->req = *req;
  job->id = request_id;
  job->port = dart_port;
  lr_count(LR_COUNT_JOBS, 1);

  lr_mutex* gm = lr_global_mutex();
  lr_mutex_lock(gm);
  lr_pool* pool = g_pool;
  if (pool) {
    lr_mutex_lock(pool->mutex);
    if (pool->tail) pool->tail->next = job; else pool->head = job;
    pool->tail = job;
    lr_cond_signal(pool->wake);
    lr_mutex_unlock(pool->mutex);
  }
  lr_mutex_unlock(gm);

  if (!pool) {
    lr_doc_release(doc);
    free(job);
    lr_count(LR_COUNT_JOBS, -1);
    return lr_fail(LR_E_ARG, "libreader is not initialised: call lr_init first");
  }
  return LR_OK;
}

LR_API void lr_cancel(int64_t request_id) {
  lr_mutex* gm = lr_global_mutex();
  if (!gm) return;
  lr_mutex_lock(gm);
  lr_pool* pool = g_pool;
  if (pool) {
    lr_mutex_lock(pool->mutex);
    for (lr_job* job = pool->head; job; job = job->next)
      if (job->id == request_id) job->cancelled = 1;
    for (int i = 0; i < pool->count; i++) {
      lr_job* job = pool->workers[i].active;
      if (job && job->id == request_id) {
        job->cancelled = 1;
        job->cookie.abort = 1;
      }
    }
    lr_mutex_unlock(pool->mutex);
  }
  lr_mutex_unlock(gm);
}

/* Caller holds doc->mutex and has checked `page`. The page fitted into max_w x max_h, opaque over white; *out_w/h
 * get its size. Throws (nothing leaks). */
static unsigned char* render_fitted(lr_doc* doc, int page, int32_t max_w, int32_t max_h, int32_t* out_w,
                                    int32_t* out_h) {
  fz_context* ctx = doc->ctx;
  fz_display_list* list = NULL;
  float* images = NULL;
  int image_count = 0;
  unsigned char* pixels = NULL;
  fz_rect bounds = fz_empty_rect;
  fz_var(list);
  fz_var(pixels);
  fz_try(ctx) {
    lr_doc_page_list(doc, page, 0, &list, &bounds, &images, &image_count);
    float pw = bounds.x1 - bounds.x0, ph = bounds.y1 - bounds.y0;
    if (!(pw > 0 && ph > 0)) fz_throw(ctx, FZ_ERROR_FORMAT, "page %d has an empty size", page);
    float scale = fminf((float)max_w / pw, (float)max_h / ph);
    int32_t w = (int32_t)fminf((float)max_w, fmaxf(1.0f, floorf(pw * scale + 0.5f)));
    int32_t h = (int32_t)fminf((float)max_h, fmaxf(1.0f, floorf(ph * scale + 0.5f)));
    pixels = alloc_pixels(w, h);
    if (!pixels) fz_throw(ctx, FZ_ERROR_SYSTEM, "out of memory (pixels)");
    rasterise(ctx, list, bounds, scale, 0, 0, w, h, pixels, NULL);
    composite_over_background(pixels, (size_t)w * (size_t)h, 0xFFFFFFFFu); /* covers are opaque */
    *out_w = w;
    *out_h = h;
  }
  fz_always(ctx) {
    fz_drop_display_list(ctx, list);
    free(images);
  }
  fz_catch(ctx) {
    free_pixels(pixels);
    fz_rethrow(ctx);
  }
  return pixels;
}

LR_API lr_status lr_render_cover(lr_doc* doc, int32_t max_w, int32_t max_h, int32_t* out_w, int32_t* out_h,
                                 int32_t* out_stride, int64_t* out_pixels) {
  if (!doc || !out_w || !out_h || !out_stride || !out_pixels)
    return lr_fail(LR_E_ARG, "lr_render_cover: NULL argument");
  *out_w = *out_h = *out_stride = 0;
  *out_pixels = 0;
  if (max_w <= 0 || max_h <= 0 || max_w > LR_MAX_TILE_DIM || max_h > LR_MAX_TILE_DIM)
    return lr_fail(LR_E_ARG, "lr_render_cover: max size %dx%d must be within 1..%d", (int)max_w, (int)max_h,
                   LR_MAX_TILE_DIM);

  lr_status status = LR_OK;
  unsigned char* pixels = NULL;
  int32_t w = 0, h = 0;
  lr_mutex_lock(doc->mutex);
  status = lr_doc_ensure_layout(doc);
  if (status != LR_OK) {
    /* the layout failed: the status says why */
  } else if (doc->page_count <= 0) {
    status = lr_fail(LR_E_RANGE, "lr_render_cover: document has no pages in the current layout");
  } else {
    fz_context* ctx = doc->ctx;
    fz_var(pixels);
    fz_try(ctx)
      pixels = render_fitted(doc, 0, max_w, max_h, &w, &h);
    fz_catch(ctx)
      status = lr_fail_caught(ctx, LR_E_RENDER, "lr_render_cover");
    /* Some EPUBs start with an empty page: use the first of the next few that is not blank, if any renders. */
    int last = doc->page_count < LR_COVER_PAGES ? doc->page_count - 1 : LR_COVER_PAGES - 1;
    for (int page = 1; status == LR_OK && page <= last && is_blank(pixels, (size_t)w * (size_t)h); page++) {
      unsigned char* next = NULL;
      int32_t nw = 0, nh = 0;
      fz_var(next);
      fz_try(ctx)
        next = render_fitted(doc, page, max_w, max_h, &nw, &nh);
      fz_catch(ctx)
        fz_ignore_error(ctx); /* keep what we have */
      if (!next) break;
      if (is_blank(next, (size_t)nw * (size_t)nh)) {
        free_pixels(next);
        continue;
      }
      free_pixels(pixels);
      pixels = next;
      w = nw;
      h = nh;
    }
  }
  lr_mutex_unlock(doc->mutex);
  if (status != LR_OK) return status;
  *out_w = w;
  *out_h = h;
  *out_stride = w * 4;
  *out_pixels = (int64_t)(intptr_t)pixels;
  return LR_OK;
}
