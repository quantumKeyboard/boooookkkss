/* Thread-local last-error message (lr_last_error). */
#include "lr_internal.h"

#include <stdarg.h>
#include <stdio.h>

#define LR_ERROR_CAP 512

static LR_THREAD_LOCAL char t_message[LR_ERROR_CAP];

LR_API const char* lr_last_error(void) {
  return t_message; /* zero-initialised per thread: "" until the first failure */
}

lr_status lr_fail(lr_status status, const char* fmt, ...) {
  va_list ap;
  va_start(ap, fmt);
  vsnprintf(t_message, sizeof t_message, fmt, ap);
  va_end(ap);
  if (t_message[0] == '\0') snprintf(t_message, sizeof t_message, "libreader error %d", (int)status);
  return status;
}

lr_status lr_fail_caught(fz_context* ctx, lr_status status, const char* what) {
  /* fz_convert_error also clears MuPDF's pending error, so the next throw does not report it as unhandled. */
  const char* msg = fz_convert_error(ctx, NULL);
  return lr_fail(status, "%s: %s", what, (msg && msg[0]) ? msg : "unknown MuPDF error");
}
