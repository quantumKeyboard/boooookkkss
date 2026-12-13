/* Tiny portable thread helpers for the C tests. */
#include "lr_test_threads.h"

#define LR_TEST_MAX_THREADS 32

typedef struct { void (*fn)(void*); void* arg; } thunk;

#ifdef _WIN32
#  define WIN32_LEAN_AND_MEAN
#  include <windows.h>

static DWORD WINAPI trampoline(LPVOID p) {
  thunk* t = (thunk*)p;
  t->fn(t->arg);
  return 0;
}

int lr_test_run_parallel(int n, void (*fn)(void*), void** args) {
  thunk t[LR_TEST_MAX_THREADS];
  HANDLE h[LR_TEST_MAX_THREADS];
  int started = 0, rc = 0;
  if (n < 1 || n > LR_TEST_MAX_THREADS) return -1;
  for (int i = 0; i < n; i++) {
    t[i].fn = fn;
    t[i].arg = args ? args[i] : NULL;
    h[started] = CreateThread(NULL, 0, trampoline, &t[i], 0, NULL);
    if (h[started]) started++; else rc = -1;
  }
  for (int i = 0; i < started; i++) {
    WaitForSingleObject(h[i], INFINITE);
    CloseHandle(h[i]);
  }
  return rc;
}

static SRWLOCK g_lock = SRWLOCK_INIT;
static CONDITION_VARIABLE g_cv = CONDITION_VARIABLE_INIT;

void lr_test_lock(void) { AcquireSRWLockExclusive(&g_lock); }
void lr_test_unlock(void) { ReleaseSRWLockExclusive(&g_lock); }
void lr_test_wait(int timeout_ms) { SleepConditionVariableSRW(&g_cv, &g_lock, (DWORD)timeout_ms, 0); }
void lr_test_notify_all(void) { WakeAllConditionVariable(&g_cv); }
void lr_test_sleep_ms(int ms) { Sleep((DWORD)ms); }
uint64_t lr_test_thread_id(void) { return (uint64_t)GetCurrentThreadId(); }
uint64_t lr_test_now_ms(void) { return (uint64_t)GetTickCount64(); }

#else
#  include <pthread.h>
#  include <time.h>

static void* trampoline(void* p) {
  thunk* t = (thunk*)p;
  t->fn(t->arg);
  return NULL;
}

int lr_test_run_parallel(int n, void (*fn)(void*), void** args) {
  thunk t[LR_TEST_MAX_THREADS];
  pthread_t th[LR_TEST_MAX_THREADS];
  int started = 0, rc = 0;
  if (n < 1 || n > LR_TEST_MAX_THREADS) return -1;
  for (int i = 0; i < n; i++) {
    t[i].fn = fn;
    t[i].arg = args ? args[i] : NULL;
    if (pthread_create(&th[started], NULL, trampoline, &t[i]) == 0) started++; else rc = -1;
  }
  for (int i = 0; i < started; i++) pthread_join(th[i], NULL);
  return rc;
}

static pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t g_cv = PTHREAD_COND_INITIALIZER;

void lr_test_lock(void) { pthread_mutex_lock(&g_lock); }
void lr_test_unlock(void) { pthread_mutex_unlock(&g_lock); }
void lr_test_wait(int timeout_ms) {
  struct timespec ts;
  clock_gettime(CLOCK_REALTIME, &ts);
  ts.tv_sec += timeout_ms / 1000;
  ts.tv_nsec += (long)(timeout_ms % 1000) * 1000000L;
  if (ts.tv_nsec >= 1000000000L) {
    ts.tv_sec++;
    ts.tv_nsec -= 1000000000L;
  }
  pthread_cond_timedwait(&g_cv, &g_lock, &ts);
}
void lr_test_notify_all(void) { pthread_cond_broadcast(&g_cv); }
void lr_test_sleep_ms(int ms) {
  struct timespec ts = {ms / 1000, (long)(ms % 1000) * 1000000L};
  nanosleep(&ts, NULL);
}
uint64_t lr_test_thread_id(void) { return (uint64_t)(uintptr_t)pthread_self(); }
uint64_t lr_test_now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000u + (uint64_t)ts.tv_nsec / 1000000u;
}
#endif

int lr_test_run_in_thread(void (*fn)(void*), void* arg) {
  void* args[1] = {arg};
  return lr_test_run_parallel(1, fn, args);
}
