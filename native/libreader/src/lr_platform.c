/* Minimal portable threading primitives (Win32 / pthreads). */
#include "lr_internal.h"

#include <stdlib.h>

#ifdef _WIN32
#  define WIN32_LEAN_AND_MEAN
#  include <windows.h>

struct lr_mutex { CRITICAL_SECTION cs; };

lr_mutex* lr_mutex_new(void) {
  lr_mutex* m = (lr_mutex*)malloc(sizeof *m);
  if (m) InitializeCriticalSection(&m->cs);
  return m;
}
void lr_mutex_free(lr_mutex* m) {
  if (!m) return;
  DeleteCriticalSection(&m->cs);
  free(m);
}
void lr_mutex_lock(lr_mutex* m) { EnterCriticalSection(&m->cs); }
void lr_mutex_unlock(lr_mutex* m) { LeaveCriticalSection(&m->cs); }

static INIT_ONCE g_once = INIT_ONCE_STATIC_INIT;
static lr_mutex* g_mutex;

static BOOL CALLBACK create_global(PINIT_ONCE once, PVOID param, PVOID* ctx) {
  (void)once; (void)param; (void)ctx;
  g_mutex = lr_mutex_new();
  return TRUE;
}
lr_mutex* lr_global_mutex(void) {
  InitOnceExecuteOnce(&g_once, create_global, NULL, NULL);
  return g_mutex;
}

#else
#  include <pthread.h>

struct lr_mutex { pthread_mutex_t mx; };

lr_mutex* lr_mutex_new(void) {
  lr_mutex* m = (lr_mutex*)malloc(sizeof *m);
  if (m && pthread_mutex_init(&m->mx, NULL) != 0) {
    free(m);
    m = NULL;
  }
  return m;
}
void lr_mutex_free(lr_mutex* m) {
  if (!m) return;
  pthread_mutex_destroy(&m->mx);
  free(m);
}
void lr_mutex_lock(lr_mutex* m) { pthread_mutex_lock(&m->mx); }
void lr_mutex_unlock(lr_mutex* m) { pthread_mutex_unlock(&m->mx); }

static pthread_once_t g_once = PTHREAD_ONCE_INIT;
static lr_mutex* g_mutex;

static void create_global(void) { g_mutex = lr_mutex_new(); }
lr_mutex* lr_global_mutex(void) {
  pthread_once(&g_once, create_global);
  return g_mutex;
}
#endif
