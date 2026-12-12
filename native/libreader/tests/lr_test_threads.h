#ifndef LR_TEST_THREADS_H
#define LR_TEST_THREADS_H

/* Runs fn(arg) on a new thread and waits for it. Returns 0 on success, -1 if the thread could not start. */
int lr_test_run_in_thread(void (*fn)(void*), void* arg);

/* Starts fn(args[i]) on n threads at once (n <= 32) and waits for all of them. Returns 0, or -1 if a thread
 * could not start (the ones that did start are still joined). */
int lr_test_run_parallel(int n, void (*fn)(void*), void** args);

#endif
