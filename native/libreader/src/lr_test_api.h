/*
 * Test-only exports, present only when libreader is built with LR_TEST_POST (i.e. -DLR_BUILD_TESTS=ON).
 * Not part of the contract: the shipped library never exports these. Used by tests/lr_tests.c.
 */
#ifndef LR_TEST_API_H
#define LR_TEST_API_H

#include "libreader.h"

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#ifdef LR_TEST_POST
struct _Dart_CObject;

/* Receives every posted result instead of Dart_PostCObject_DL; same signature. Return false to simulate a closed
 * port (libreader then frees the pixels itself). Called on worker threads (and on the thread that calls
 * lr_shutdown / lr_doc_close for cancelled jobs). NULL = no hook: async calls need Dart API data again. */
typedef bool (*lr_test_post_fn)(int64_t port, struct _Dart_CObject* message);
LR_API void lr_test_set_post_hook(lr_test_post_fn fn);

/* Called on the worker thread right after a tile was rasterised successfully and before the final cancellation
 * check, so a test can cancel a request that is running. NULL = no hook. */
typedef void (*lr_test_rendered_fn)(int64_t request_id);
LR_API void lr_test_set_rendered_hook(lr_test_rendered_fn fn);

/* Live counts of things libreader allocated and has not released yet. All zero once every document is closed,
 * every pixel buffer freed and lr_shutdown has run (the base MuPDF context is then gone too) — except
 * mupdf_ft_blocks, where HarfBuzz keeps a few blocks in statics for the life of the process (see
 * third_party/mupdf/source/fitz/harfbuzz.c); that number must not grow with more work. */
typedef struct {
  int64_t mupdf_blocks;    /* blocks allocated through MuPDF's allocator (all contexts), FreeType lock not held */
  int64_t mupdf_ft_blocks; /* blocks allocated while holding MuPDF's FreeType lock (FreeType + HarfBuzz) */
  int64_t pixel_buffers;  /* tile/cover pixels not yet passed to lr_free_pixels */
  int64_t jobs;           /* render requests queued or running */
  int64_t docs;           /* lr_doc structs alive (closed documents stay alive while jobs reference them) */
  int64_t text_buffers;   /* page-text arrays and strings not yet passed to lr_free_page_text / lr_free_string */
} lr_test_counts;
LR_API void lr_test_get_counts(lr_test_counts* out);

/* 1 while a render pool takes requests; lr_shutdown detaches it (0) just before stopping it. */
LR_API int lr_test_pool_attached(void);

/* Holds / releases a document's mutex as a long MuPDF call (layout, search) would. */
LR_API void lr_test_lock_doc(lr_doc* doc);
LR_API void lr_test_unlock_doc(lr_doc* doc);
#endif

#ifdef __cplusplus
}
#endif
#endif
