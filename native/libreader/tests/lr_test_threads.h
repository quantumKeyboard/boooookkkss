#ifndef LR_TEST_THREADS_H
#define LR_TEST_THREADS_H

#include <stdint.h>

/* Runs fn(arg) on a new thread and waits for it. Returns 0 on success, -1 if the thread could not start. */
int lr_test_run_in_thread(void (*fn)(void*), void* arg);

/* Starts fn(args[i]) on n threads at once (n <= 32) and waits for all of them. Returns 0, or -1 if a thread
 * could not start (the ones that did start are still joined). */
int lr_test_run_parallel(int n, void (*fn)(void*), void** args);

/* One process-wide monitor for the tests' own synchronisation (e.g. the captured-post list). */
void lr_test_lock(void);
void lr_test_unlock(void);
void lr_test_wait(int timeout_ms); /* lock held; returns when notified or after timeout_ms */
void lr_test_notify_all(void);

void     lr_test_sleep_ms(int ms);
uint64_t lr_test_thread_id(void);
uint64_t lr_test_now_ms(void);

#endif
