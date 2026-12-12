/*
 * Library lifecycle: the base fz_context and MuPDF's lock callbacks.
 *
 * Each document gets its own fz_clone_context (see lr_doc.c). The base context must be the LAST context dropped
 * (MuPDF's teardown crashes when a clone outlives its master), so libreader counts live clones:
 *  - lr_shutdown marks the library uninitialised; the base is dropped now if no clones are live, otherwise by the
 *    lr_release_cloned_context that releases the last one. Open documents keep working until closed.
 *  - lr_init while a drop is pending simply re-uses the base.
 * The FZ_LOCK_MAX mutexes are created once per process and never destroyed.
 */
#include "lr_internal.h"

#define LR_MAX_WORKER_THREADS 64

/* All guarded by lr_global_mutex(). */
static lr_mutex* g_fz_locks[FZ_LOCK_MAX];
static fz_context* g_base;
static int g_initialised;           /* lr_init succeeded and lr_shutdown has not been called since */
static int g_live_clones;
static void* g_dart_api_dl_data;    /* used by the async API (ticket 103) */
static int32_t g_worker_threads;    /* 0 = default; workers arrive in ticket 103 */

static void lock_cb(void* user, int lock) { lr_mutex_lock(g_fz_locks[lock]); }
static void unlock_cb(void* user, int lock) { lr_mutex_unlock(g_fz_locks[lock]); }

/* MuPDF's default callbacks print to stderr; libreader reports errors through lr_last_error instead. */
static void quiet_cb(void* user, const char* message) {}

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
  fz_context* ctx = fz_new_context(NULL, &locks, store);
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
  g_base = ctx;
  return LR_OK;
}

/* Caller holds the global mutex. */
static void drop_base_if_unused(void) {
  if (!g_initialised && g_live_clones == 0 && g_base) {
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

  lr_status status = LR_OK;
  lr_mutex_lock(gm);
  /* A repeated lr_init (e.g. after a Dart hot restart) keeps the existing context and its store limit. */
  if (!g_base) status = create_base(store_limit_bytes);
  if (status == LR_OK) {
    g_initialised = 1;
    g_dart_api_dl_data = dart_api_dl_data;
    g_worker_threads = worker_threads;
  }
  lr_mutex_unlock(gm);
  return status;
}

LR_API void lr_shutdown(void) {
  lr_mutex* gm = lr_global_mutex();
  if (!gm) return;
  lr_mutex_lock(gm);
  g_initialised = 0;
  g_dart_api_dl_data = NULL;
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
  else if (!(*out = fz_clone_context(g_base)))
    status = lr_fail(LR_E_OOM, "cannot clone MuPDF context");
  else
    g_live_clones++;
  lr_mutex_unlock(gm);
  return status;
}

void lr_release_cloned_context(fz_context* clone) {
  if (!clone) return;
  lr_mutex* gm = lr_global_mutex(); /* non-NULL: a clone exists only after lr_init got it */
  lr_mutex_lock(gm);
  fz_drop_context(clone);
  g_live_clones--;
  drop_base_if_unused();
  lr_mutex_unlock(gm);
}
