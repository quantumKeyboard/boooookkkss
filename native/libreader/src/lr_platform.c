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

struct lr_cond { CONDITION_VARIABLE cv; };

lr_cond* lr_cond_new(void) {
  lr_cond* c = (lr_cond*)malloc(sizeof *c);
  if (c) InitializeConditionVariable(&c->cv);
  return c;
}
void lr_cond_free(lr_cond* c) { free(c); }
void lr_cond_wait(lr_cond* c, lr_mutex* m) { SleepConditionVariableCS(&c->cv, &m->cs, INFINITE); }
void lr_cond_signal(lr_cond* c) { WakeConditionVariable(&c->cv); }
void lr_cond_broadcast(lr_cond* c) { WakeAllConditionVariable(&c->cv); }

struct lr_thread { HANDLE handle; void (*fn)(void*); void* arg; };

static DWORD WINAPI thread_main(LPVOID p) {
  lr_thread* t = (lr_thread*)p;
  t->fn(t->arg);
  return 0;
}
lr_thread* lr_thread_start(void (*fn)(void*), void* arg) {
  lr_thread* t = (lr_thread*)malloc(sizeof *t);
  if (!t) return NULL;
  t->fn = fn;
  t->arg = arg;
  t->handle = CreateThread(NULL, 0, thread_main, t, 0, NULL);
  if (!t->handle) {
    free(t);
    return NULL;
  }
  return t;
}
void lr_thread_join(lr_thread* t) {
  WaitForSingleObject(t->handle, INFINITE);
  CloseHandle(t->handle);
  free(t);
}

int lr_cpu_count(void) {
  SYSTEM_INFO info;
  GetSystemInfo(&info);
  return info.dwNumberOfProcessors > 0 ? (int)info.dwNumberOfProcessors : 1;
}

int64_t lr_atomic_add(volatile int64_t* p, int64_t delta) {
  return InterlockedExchangeAdd64((volatile LONG64*)p, delta) + delta;
}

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
#  include <unistd.h>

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

struct lr_cond { pthread_cond_t cv; };

lr_cond* lr_cond_new(void) {
  lr_cond* c = (lr_cond*)malloc(sizeof *c);
  if (c && pthread_cond_init(&c->cv, NULL) != 0) {
    free(c);
    c = NULL;
  }
  return c;
}
void lr_cond_free(lr_cond* c) {
  if (!c) return;
  pthread_cond_destroy(&c->cv);
  free(c);
}
void lr_cond_wait(lr_cond* c, lr_mutex* m) { pthread_cond_wait(&c->cv, &m->mx); }
void lr_cond_signal(lr_cond* c) { pthread_cond_signal(&c->cv); }
void lr_cond_broadcast(lr_cond* c) { pthread_cond_broadcast(&c->cv); }

struct lr_thread { pthread_t th; void (*fn)(void*); void* arg; };

static void* thread_main(void* p) {
  lr_thread* t = (lr_thread*)p;
  t->fn(t->arg);
  return NULL;
}
lr_thread* lr_thread_start(void (*fn)(void*), void* arg) {
  lr_thread* t = (lr_thread*)malloc(sizeof *t);
  if (!t) return NULL;
  t->fn = fn;
  t->arg = arg;
  if (pthread_create(&t->th, NULL, thread_main, t) != 0) {
    free(t);
    return NULL;
  }
  return t;
}
void lr_thread_join(lr_thread* t) {
  pthread_join(t->th, NULL);
  free(t);
}

int lr_cpu_count(void) {
  long n = sysconf(_SC_NPROCESSORS_ONLN);
  return n > 0 ? (int)n : 1;
}

int64_t lr_atomic_add(volatile int64_t* p, int64_t delta) { return __atomic_add_fetch(p, delta, __ATOMIC_SEQ_CST); }

static pthread_once_t g_once = PTHREAD_ONCE_INIT;
static lr_mutex* g_mutex;

static void create_global(void) { g_mutex = lr_mutex_new(); }
lr_mutex* lr_global_mutex(void) {
  pthread_once(&g_once, create_global);
  return g_mutex;
}
#endif
