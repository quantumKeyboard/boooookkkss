/*
 * Reader fonts (proposal 302): font files registered under a CSS family name, served to MuPDF's HTML engine through
 * its system-font hook (fz_install_load_system_font_funcs). fz_load_html_font asks the hook only for families that
 * are neither @font-face rules nor MuPDF built-ins, so registered fonts never replace a publisher's own fonts.
 *
 * The registry is process-wide and guarded by its own mutex, which is always taken last (the hook runs while a
 * document mutex is held). Entries keep the file bytes as an fz_buffer; each lookup makes a new fz_font from them,
 * which the document's HTML font set then caches. lr_fonts_release drops everything when the base context goes.
 */
#include "lr_internal.h"

#include <ctype.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
  char* family;
  int bold;
  int italic;
  fz_buffer* data;
} lr_font_entry;

static lr_mutex* g_font_mutex; /* created under the global mutex, never destroyed */
static lr_font_entry* g_fonts;
static int g_font_count;
static int g_font_capacity;

static int same_family(const char* a, const char* b) {
  for (; *a && *b; a++, b++)
    if (tolower((unsigned char)*a) != tolower((unsigned char)*b)) return 0;
  return *a == *b;
}

static lr_mutex* font_mutex(void) {
  lr_mutex* gm = lr_global_mutex();
  if (!gm) return NULL;
  lr_mutex_lock(gm);
  if (!g_font_mutex) g_font_mutex = lr_mutex_new();
  lr_mutex* m = g_font_mutex;
  lr_mutex_unlock(gm);
  return m;
}

/* MuPDF's system-font hook. Runs on whatever context lays out a document. May throw (MuPDF catches it). */
static fz_font* load_registered_font(fz_context* ctx, const char* name, int bold, int italic,
                                     int needs_exact_metrics) {
  (void)needs_exact_metrics;
  if (!name || !g_font_mutex) return NULL;
  fz_buffer* data = NULL;
  int got_bold = 0, got_italic = 0, best = -1;
  lr_mutex_lock(g_font_mutex);
  for (int i = 0; i < g_font_count; i++) {
    if (!same_family(name, g_fonts[i].family)) continue;
    int score = 2 * (g_fonts[i].italic == italic) + (g_fonts[i].bold == bold);
    if (score > best) {
      best = score;
      data = g_fonts[i].data;
      got_bold = g_fonts[i].bold;
      got_italic = g_fonts[i].italic;
    }
  }
  if (data) fz_keep_buffer(ctx, data); /* reference counting cannot throw */
  lr_mutex_unlock(g_font_mutex);
  if (!data) return NULL;

  fz_font* font = NULL;
  fz_try(ctx) font = fz_new_font_from_buffer(ctx, NULL, data, 0, 0);
  fz_always(ctx) fz_drop_buffer(ctx, data);
  fz_catch(ctx) fz_rethrow(ctx);
  if (bold && !got_bold) font->flags.fake_bold = 1;
  if (italic && !got_italic) font->flags.fake_italic = 1;
  return font;
}

void lr_fonts_install(fz_context* base) { fz_install_load_system_font_funcs(base, load_registered_font, NULL, NULL); }

void lr_fonts_release(fz_context* ctx) {
  if (!g_font_mutex) return;
  lr_mutex_lock(g_font_mutex);
  for (int i = 0; i < g_font_count; i++) {
    fz_drop_buffer(ctx, g_fonts[i].data);
    free(g_fonts[i].family);
  }
  free(g_fonts);
  g_fonts = NULL;
  g_font_count = g_font_capacity = 0;
  lr_mutex_unlock(g_font_mutex);
}

/* Takes ownership of `data` (and drops it on failure). */
static lr_status add_entry(fz_context* ctx, const char* family, int bold, int italic, fz_buffer* data) {
  lr_status status = LR_OK;
  fz_buffer* old = NULL;
  lr_mutex_lock(g_font_mutex);
  int i = 0;
  while (i < g_font_count &&
         !(same_family(family, g_fonts[i].family) && g_fonts[i].bold == bold && g_fonts[i].italic == italic))
    i++;
  if (i < g_font_count) {
    old = g_fonts[i].data;
    g_fonts[i].data = data;
  } else {
    char* copy = (char*)malloc(strlen(family) + 1);
    if (copy && g_font_count == g_font_capacity) {
      int cap = g_font_capacity ? g_font_capacity * 2 : 16;
      lr_font_entry* grown = (lr_font_entry*)realloc(g_fonts, (size_t)cap * sizeof *grown);
      if (grown) {
        g_fonts = grown;
        g_font_capacity = cap;
      }
    }
    if (!copy || g_font_count == g_font_capacity) {
      free(copy);
      old = data;
      status = lr_fail(LR_E_OOM, "lr_register_font: out of memory");
    } else {
      strcpy(copy, family);
      g_fonts[g_font_count++] = (lr_font_entry){copy, bold, italic, data};
    }
  }
  lr_mutex_unlock(g_font_mutex);
  fz_drop_buffer(ctx, old);
  return status;
}

LR_API lr_status lr_register_font(const char* utf8_family, const char* utf8_path, int32_t bold, int32_t italic) {
  if (!utf8_family || !utf8_family[0]) return lr_fail(LR_E_ARG, "lr_register_font: family must be a non-empty string");
  if (!utf8_path) return lr_fail(LR_E_ARG, "lr_register_font: path is NULL");
  if ((bold != 0 && bold != 1) || (italic != 0 && italic != 1))
    return lr_fail(LR_E_ARG, "lr_register_font: bold and italic must be 0 or 1, got %d, %d", (int)bold, (int)italic);
  if (!font_mutex()) return lr_fail(LR_E_OOM, "lr_register_font: out of memory");

  fz_context* ctx = NULL;
  lr_status status = lr_clone_base_context(&ctx);
  if (status != LR_OK) return status;

  fz_buffer* data = NULL;
  fz_font* probe = NULL;
  fz_var(data);
  fz_var(probe);
  fz_try(ctx) {
    data = fz_read_file(ctx, utf8_path);
    probe = fz_new_font_from_buffer(ctx, NULL, data, 0, 0); /* rejects files that are not fonts */
  }
  fz_always(ctx) fz_drop_font(ctx, probe);
  fz_catch(ctx) {
    fz_drop_buffer(ctx, data);
    data = NULL;
    status = lr_fail_caught(ctx, LR_E_OPEN, "lr_register_font: cannot load the font file");
  }
  if (status == LR_OK) status = add_entry(ctx, utf8_family, bold, italic, data);
  lr_release_cloned_context(ctx);
  return status;
}
