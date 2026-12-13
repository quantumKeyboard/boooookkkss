/*
 * Posting results to Dart through the Dart API DL (dart_api_dl.c from the Dart SDK).
 *
 * lr_init passes NativeApi.initializeApiDLData here. Test builds (LR_TEST_POST) can install a hook that receives
 * the same Dart_CObject messages instead, so the C tests exercise the real message layout.
 */
#include "lr_internal.h"
#include "lr_test_api.h"

#include "dart_api_dl.h"

/* Guarded by lr_global_mutex(); set once Dart_InitializeApiDL succeeded and never cleared (the function pointers
 * stay valid for the life of the process). */
static int g_dart_ready;

lr_status lr_dart_init(void* dart_api_dl_data) {
  if (!dart_api_dl_data) return LR_OK; /* synchronous use only (and the C tests) */
  /* Re-initialising would rewrite the function pointers workers may be calling (same values, still a race). */
  if (g_dart_ready) return LR_OK;
  if (Dart_InitializeApiDL(dart_api_dl_data) != 0)
    return lr_fail(LR_E_ARG, "lr_init: incompatible Dart API DL data (Dart_InitializeApiDL failed)");
  g_dart_ready = 1;
  return LR_OK;
}

#ifdef LR_TEST_POST
static lr_mutex* g_hook_mutex;
static lr_test_post_fn g_hook;

static lr_test_post_fn current_hook(void) {
  lr_mutex* gm = lr_global_mutex();
  lr_mutex_lock(gm);
  if (!g_hook_mutex) g_hook_mutex = lr_mutex_new();
  lr_mutex* hm = g_hook_mutex;
  lr_mutex_unlock(gm);
  lr_mutex_lock(hm);
  lr_test_post_fn fn = g_hook;
  lr_mutex_unlock(hm);
  return fn;
}

LR_API void lr_test_set_post_hook(lr_test_post_fn fn) {
  current_hook(); /* creates the mutex */
  lr_mutex_lock(g_hook_mutex);
  g_hook = fn;
  lr_mutex_unlock(g_hook_mutex);
}

static lr_test_rendered_fn g_rendered_hook; /* guarded by g_hook_mutex */

LR_API void lr_test_set_rendered_hook(lr_test_rendered_fn fn) {
  current_hook(); /* creates the mutex */
  lr_mutex_lock(g_hook_mutex);
  g_rendered_hook = fn;
  lr_mutex_unlock(g_hook_mutex);
}

void lr_test_notify_rendered(int64_t request_id) {
  current_hook(); /* creates the mutex */
  lr_mutex_lock(g_hook_mutex);
  lr_test_rendered_fn fn = g_rendered_hook;
  lr_mutex_unlock(g_hook_mutex);
  if (fn) fn(request_id);
}
#endif

int lr_async_available(void) {
#ifdef LR_TEST_POST
  if (current_hook()) return 1;
#endif
  lr_mutex* gm = lr_global_mutex();
  lr_mutex_lock(gm);
  int ready = g_dart_ready;
  lr_mutex_unlock(gm);
  return ready;
}

int lr_post_tile_result(int64_t port, int64_t request_id, lr_status status, int32_t width, int32_t height,
                        int32_t stride, int64_t pixels_address) {
  const int64_t values[6] = {request_id, (int64_t)status, width, height, stride, pixels_address};
  Dart_CObject items[6];
  Dart_CObject* item_ptrs[6];
  for (int i = 0; i < 6; i++) {
    items[i].type = Dart_CObject_kInt64;
    items[i].value.as_int64 = values[i];
    item_ptrs[i] = &items[i];
  }
  Dart_CObject message;
  message.type = Dart_CObject_kArray;
  message.value.as_array.length = 6;
  message.value.as_array.values = item_ptrs;

#ifdef LR_TEST_POST
  lr_test_post_fn hook = current_hook();
  if (hook) return hook(port, &message) ? 1 : 0;
#endif
  lr_mutex* gm = lr_global_mutex();
  lr_mutex_lock(gm);
  int ready = g_dart_ready;
  lr_mutex_unlock(gm);
  if (!ready) return 0;
  return Dart_PostCObject_DL(port, &message) ? 1 : 0;
}
