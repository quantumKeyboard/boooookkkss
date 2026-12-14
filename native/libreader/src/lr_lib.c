/*
 * Library lifecycle: the base fz_context and MuPDF's lock callbacks.
 *
 * Each document gets its own fz_clone_context (see lr_doc.c). The base context must be the LAST context dropped
 * (MuPDF's teardown crashes when a clone outlives its master), so libreader counts live clones:
 *  - lr_shutdown marks the library uninitialised; the base is dropped now if no clones are live, otherwise by the
 *    lr_release_cloned_context that releases the last one. Open documents keep working until closed.
 *  - lr_init while a drop is pending simply re-uses the base.
 * The FZ_LOCK_MAX mutexes are created once per process and never destroyed.
 *
 * Render workers (lr_render.c) each own a clone too. lr_init starts the pool once; a repeated lr_init keeps it
 * (its worker count is ignored). lr_shutdown detaches the pool under the global mutex and stops it outside it,
 * because stopping joins workers that may themselves need the global mutex to release a document.
 */
#include "lr_internal.h"
#include "lr_test_api.h"

#include <stdlib.h>

#define LR_MAX_WORKER_THREADS 64

/* All guarded by lr_global_mutex(). */
static lr_mutex* g_fz_locks[FZ_LOCK_MAX];
static fz_context* g_base;
static int g_initialised;           /* lr_init succeeded and lr_shutdown has not been called since */
static int g_live_clones;

static volatile int64_t g_counts[LR_COUNT_MAX]; /* atomic */

void lr_count(lr_counter which, int64_t delta) { lr_atomic_add(&g_counts[which], delta); }

#ifdef LR_TEST_POST
LR_API void lr_test_get_counts(lr_test_counts* out) {
  out->mupdf_blocks = lr_atomic_add(&g_counts[LR_COUNT_MUPDF_BLOCKS], 0);
  out->mupdf_ft_blocks = lr_atomic_add(&g_counts[LR_COUNT_MUPDF_FT_BLOCKS], 0);
  out->pixel_buffers = lr_atomic_add(&g_counts[LR_COUNT_PIXEL_BUFFERS], 0);
  out->jobs = lr_atomic_add(&g_counts[LR_COUNT_JOBS], 0);
  out->docs = lr_atomic_add(&g_counts[LR_COUNT_DOCS], 0);
  out->text_buffers = lr_atomic_add(&g_counts[LR_COUNT_TEXT_BUFFERS], 0);
}

/*
 * Test builds give MuPDF a counting allocator so the tests can prove everything is released. Each block carries a
 * 16-byte header (keeps malloc's alignment) recording which counter it belongs to: blocks allocated while this
 * thread holds MuPDF's FreeType lock (FreeType and HarfBuzz work) are counted apart, because HarfBuzz keeps a few
 * blocks in statics for the life of the process (documented in third_party/mupdf/source/fitz/harfbuzz.c).
 * Shipped builds use MuPDF's default allocator.
 */
#define LR_ALLOC_HEADER 16
static LR_THREAD_LOCAL int t_freetype_lock_depth;

static void* count_malloc(void* user, size_t size) {
  if (size > SIZE_MAX - LR_ALLOC_HEADER) return NULL;
  unsigned char* raw = (unsigned char*)malloc(size + LR_ALLOC_HEADER);
  if (!raw) return NULL;
  int which = t_freetype_lock_depth > 0 ? LR_COUNT_MUPDF_FT_BLOCKS : LR_COUNT_MUPDF_BLOCKS;
  *(int*)raw = which;
  lr_count((lr_counter)which, 1);
  return raw + LR_ALLOC_HEADER;
}
static void count_free(void* user, void* p) {
  if (!p) return;
  unsigned char* raw = (unsigned char*)p - LR_ALLOC_HEADER;
  lr_count((lr_counter)*(int*)raw, -1);
  free(raw);
}
static void* count_realloc(void* user, void* old, size_t size) {
  if (!old) return count_malloc(user, size);
  if (size == 0) {
    count_free(user, old);
    return NULL;
  }
  if (size > SIZE_MAX - LR_ALLOC_HEADER) return NULL;
  /* The header (and so the counter) moves with the block; on failure `old` stays allocated. */
  unsigned char* raw = (unsigned char*)realloc((unsigned char*)old - LR_ALLOC_HEADER, size + LR_ALLOC_HEADER);
  return raw ? raw + LR_ALLOC_HEADER : NULL;
}

static void lock_cb(void* user, int lock) {
  lr_mutex_lock(g_fz_locks[lock]);
  if (lock == FZ_LOCK_FREETYPE) t_freetype_lock_depth++;
}
static void unlock_cb(void* user, int lock) {
  if (lock == FZ_LOCK_FREETYPE) t_freetype_lock_depth--;
  lr_mutex_unlock(g_fz_locks[lock]);
}
#else
static void lock_cb(void* user, int lock) { lr_mutex_lock(g_fz_locks[lock]); }
static void unlock_cb(void* user, int lock) { lr_mutex_unlock(g_fz_locks[lock]); }
#endif

/* MuPDF's default callbacks print to stderr; libreader reports errors through lr_last_error instead. */
static void quiet_cb(void* user, const char* message) {}

/* Caller holds the global mutex. */
static fz_context* clone_locked(void) {
  fz_context* clone = fz_clone_context(g_base);
  if (clone) g_live_clones++;
  return clone;
}

/* Caller holds the global mutex. */
static void drop_base_if_unused(void);
static void release_locked(fz_context* clone) {
  fz_drop_context(clone);
  g_live_clones--;
  drop_base_if_unused();
}

static int default_worker_count(void) {
  int n = lr_cpu_count() - 1;
  if (n > 4) n = 4;
  return n < 1 ? 1 : n;
}

/* Caller holds the global mutex and g_base exists. */
static lr_status start_pool_locked(int32_t worker_threads) {
  int n = worker_threads > 0 ? worker_threads : default_worker_count();
  fz_context** ctxs = (fz_context**)calloc((size_t)n, sizeof *ctxs);
  if (!ctxs) return lr_fail(LR_E_OOM, "lr_init: out of memory (workers)");
  int made = 0;
  while (made < n && (ctxs[made] = clone_locked()) != NULL) made++;
  lr_pool* pool = made == n ? lr_pool_start(ctxs, n) : NULL;
  if (!pool) {
    for (int i = 0; i < made; i++) release_locked(ctxs[i]);
    free(ctxs);
    return lr_fail(LR_E_OOM, "lr_init: cannot start %d render workers", n);
  }
  free(ctxs); /* the pool copied the pointers */
  lr_pool_set_current(pool);
  return LR_OK;
}

static int ensure_fz_locks(void) {
  for (int i = 0; i < FZ_LOCK_MAX; i++) {
    if (!g_fz_locks[i]) g_fz_locks[i] = lr_mutex_new();
    if (!g_fz_locks[i]) return 0;
  }
  return 1;
}

/* Caller holds the global mutex. */
static lr_status create_base(int64_t store_limit_bytes) {
  if (!ensure_fz_locks()) return lr_fail(LR_E_OOM, "lr_init: out of memory (locks)");
  fz_locks_context locks = {NULL, lock_cb, unlock_cb};
  size_t store = store_limit_bytes == 0 ? (size_t)FZ_STORE_DEFAULT : (size_t)store_limit_bytes;
#ifdef LR_TEST_POST
  fz_alloc_context alloc = {NULL, count_malloc, count_realloc, count_free};
  fz_context* ctx = fz_new_context(&alloc, &locks, store);
#else
  fz_context* ctx = fz_new_context(NULL, &locks, store);
#endif
  if (!ctx) return lr_fail(LR_E_OOM, "lr_init: cannot create MuPDF context");

  lr_status status = LR_OK;
  fz_set_error_callback(ctx, quiet_cb, NULL);
  fz_set_warning_callback(ctx, quiet_cb, NULL);
  fz_try(ctx)
    fz_register_document_handlers(ctx);
  fz_catch(ctx)
    status = lr_fail_caught(ctx, LR_E_INTERNAL, "lr_init: cannot register document handlers");
  if (status != LR_OK) {
    fz_drop_context(ctx);
    return status;
  }
  lr_fonts_install(ctx);
  g_base = ctx;
  return LR_OK;
}

/* Caller holds the global mutex. */
static void drop_base_if_unused(void) {
  if (!g_initialised && g_live_clones == 0 && g_base) {
    lr_fonts_release(g_base);
    fz_drop_context(g_base);
    g_base = NULL;
  }
}

LR_API lr_status lr_init(void* dart_api_dl_data, int32_t worker_threads, int64_t store_limit_bytes) {
  if (worker_threads < 0 || worker_threads > LR_MAX_WORKER_THREADS)
    return lr_fail(LR_E_ARG, "lr_init: worker_threads must be 0 (default) .. %d, got %d",
                   LR_MAX_WORKER_THREADS, (int)worker_threads);
  if (store_limit_bytes < 0)
    return lr_fail(LR_E_ARG, "lr_init: store_limit_bytes must be >= 0 (0 = default), got %lld",
                   (long long)store_limit_bytes);

  lr_mutex* gm = lr_global_mutex();
  if (!gm) return lr_fail(LR_E_OOM, "lr_init: out of memory");

  lr_mutex_lock(gm);
  lr_status status = lr_dart_init(dart_api_dl_data);
  /* A repeated lr_init (e.g. after a Dart hot restart) keeps the existing context, store limit and workers. */
  if (status == LR_OK && !g_base) status = create_base(store_limit_bytes);
  if (status == LR_OK && !lr_pool_current()) {
    status = start_pool_locked(worker_threads);
    if (status != LR_OK) drop_base_if_unused(); /* g_initialised is still 0 here */
  }
  if (status == LR_OK) g_initialised = 1;
  lr_mutex_unlock(gm);
  return status;
}

LR_API void lr_shutdown(void) {
  lr_mutex* gm = lr_global_mutex();
  if (!gm) return;
  lr_mutex_lock(gm);
  g_initialised = 0;
  lr_pool* pool = lr_pool_current();
  lr_pool_set_current(NULL);
  lr_mutex_unlock(gm);

  if (pool) lr_pool_stop(pool); /* releases the worker clones; the last one may drop the base */

  lr_mutex_lock(gm);
  drop_base_if_unused();
  lr_mutex_unlock(gm);
}

lr_status lr_clone_base_context(fz_context** out) {
  *out = NULL;
  lr_mutex* gm = lr_global_mutex();
  if (!gm) return lr_fail(LR_E_OOM, "out of memory");
  lr_status status = LR_OK;
  lr_mutex_lock(gm);
  if (!g_initialised)
    status = lr_fail(LR_E_ARG, "libreader is not initialised: call lr_init first");
  else if (!(*out = clone_locked()))
    status = lr_fail(LR_E_OOM, "cannot clone MuPDF context");
  lr_mutex_unlock(gm);
  return status;
}

void lr_release_cloned_context(fz_context* clone) {
  if (!clone) return;
  lr_mutex* gm = lr_global_mutex(); /* non-NULL: a clone exists only after lr_init got it */
  lr_mutex_lock(gm);
  release_locked(clone);
  lr_mutex_unlock(gm);
}
