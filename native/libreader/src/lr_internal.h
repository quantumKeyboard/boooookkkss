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

/* Process-wide mutex guarding the library state; created on first use, never destroyed. NULL only on OOM. */
lr_mutex* lr_global_mutex(void);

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

/* ---------- documents (lr_doc.c) ---------- */
struct lr_doc {
  fz_context*  ctx;        /* clone owned by this document; used only while holding `mutex` */
  lr_mutex*    mutex;      /* serialises every call on this document */
  fz_document* fz;
  lr_format    format;
  int          reflowable;
  int          has_text_layer;  /* -1 = not probed yet */
  /* Reflowable only: first global page of each chapter, chapter_count + 1 entries (last = page_count).
   * After a failed layout: NULL with chapter_count == page_count == 0. */
  int*         chapter_first_page;
  int          chapter_count;
  int          page_count;
};

#endif
