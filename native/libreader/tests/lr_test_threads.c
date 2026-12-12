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

#else
#  include <pthread.h>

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
#endif

int lr_test_run_in_thread(void (*fn)(void*), void* arg) {
  void* args[1] = {arg};
  return lr_test_run_parallel(1, fn, args);
}
