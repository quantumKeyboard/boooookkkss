/*
 * libreader.h — the ONLY native API the Dart side may call.
 * Contract owner: docs/modules/libreader.md.  Changing this file requires an ADR.
 *
 * Rules:
 *  - All functions are callable from any Dart isolate. Long work is async (posts to a Dart port).
 *  - No MuPDF types or exceptions cross this boundary. Errors are return codes + lr_last_error().
 *  - Every pointer returned by libreader must be released with the matching lr_free_* function.
 *  - Strings are UTF-8, NUL-terminated. Offsets are UTF-16 code-unit offsets (match Dart String indices).
 */
#ifndef LIBREADER_H
#define LIBREADER_H

#include <stdint.h>

#ifdef _WIN32
#  define LR_API __declspec(dllexport)
#else
#  define LR_API __attribute__((visibility("default")))
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* ---------- status ---------- */
typedef enum {
  LR_OK = 0,
  LR_E_ARG = 1,         /* bad argument */
  LR_E_OPEN = 2,        /* cannot open / unsupported format */
  LR_E_PASSWORD = 3,    /* encrypted document */
  LR_E_RANGE = 4,       /* page/chapter/offset out of range */
  LR_E_RENDER = 5,
  LR_E_CANCELLED = 6,
  LR_E_OOM = 7,
  LR_E_INTERNAL = 99
} lr_status;

/* Thread-local message for the last non-OK status on this thread. Never NULL. */
LR_API const char* lr_last_error(void);

/* ---------- library lifecycle ---------- */
/* Must be called once with the result of NativeApi.initializeApiDLData before any async call. */
LR_API lr_status lr_init(void* dart_api_dl_data, int32_t worker_threads, int64_t store_limit_bytes);
LR_API void      lr_shutdown(void);

/* Makes a font file available to reflowable layout under a CSS font-family name (matched case-insensitively).
 * Call after lr_init and before lr_layout needs it; registering the same family/bold/italic again replaces it.
 * The file is read now. A family without the requested style uses its closest registered style, with bold/italic
 * synthesised. Fonts stay registered until the library is released (lr_shutdown and the last document closed).
 * bold, italic: 0 or 1. Errors: LR_E_ARG (not initialised, bad argument), LR_E_OPEN (unreadable or not a font). */
LR_API lr_status lr_register_font(const char* utf8_family, const char* utf8_path, int32_t bold, int32_t italic);

/* ---------- documents ---------- */
typedef struct lr_doc lr_doc;   /* opaque */

typedef enum { LR_FMT_UNKNOWN = 0, LR_FMT_PDF, LR_FMT_EPUB, LR_FMT_MOBI, LR_FMT_FB2,
               LR_FMT_XPS, LR_FMT_CBZ, LR_FMT_IMAGE, LR_FMT_TXT } lr_format;

typedef struct {
  lr_format format;
  int32_t   reflowable;      /* 1 = layout depends on lr_layout */
  int32_t   chapter_count;   /* reflowable: spine items (0 until its first layout); fixed: == page_count */
  int32_t   page_count;      /* for current layout; 0 for a reflowable document until its first lr_layout (or a call that lays it out itself: cover, chapter text, search, outline) */
  int32_t   has_text_layer;  /* 0 for image-only docs (scanned PDF, CBZ) */
  char*     title;           /* may be NULL */
  char*     author;          /* may be NULL */
} lr_doc_info;

LR_API lr_status lr_doc_open(const char* utf8_path, lr_doc** out_doc);
LR_API void      lr_doc_close(lr_doc* doc);
LR_API lr_status lr_doc_info_get(lr_doc* doc, lr_doc_info* out_info);
LR_API void      lr_free_doc_info(lr_doc_info* info);

/* ---------- layout (reflowable only; no-op OK for fixed) ---------- */
typedef struct {
  float       page_width_pt;
  float       page_height_pt;   /* the viewport height; continuous scroll stacks pages (ADR 0009) */
  float       font_size_pt;
  const char* user_css;         /* fonts, colours, margins, line-height; may be NULL */
} lr_layout_params;

LR_API lr_status lr_layout(lr_doc* doc, const lr_layout_params* params, int32_t* out_page_count);

/* Page <-> location mapping for the current layout. */
typedef struct { int32_t chapter; int32_t page_in_chapter; } lr_location;
LR_API lr_status lr_page_to_location(lr_doc* doc, int32_t page, lr_location* out);
LR_API lr_status lr_location_to_page(lr_doc* doc, lr_location loc, int32_t* out_page);
LR_API lr_status lr_page_size(lr_doc* doc, int32_t page, float* out_w_pt, float* out_h_pt);

/* ---------- rendering (async) ---------- */
typedef struct {
  int32_t page;
  float   scale;          /* device pixels per point */
  int32_t x, y, w, h;     /* tile rect in device pixels, relative to page origin */
  int32_t invert_text;    /* 1 = invert colours except image blocks (dark themes for fixed docs) */
  uint32_t background_rgba;
} lr_tile_request;

/*
 * Queues a render. On completion posts to `dart_port` a Dart list:
 *   [request_id:int, status:int, width:int, height:int, stride:int, pixels_address:int]
 * Pixels are RGBA8888 premultiplied. Release with lr_free_pixels(pixels_address) after the image is created.
 */
LR_API lr_status lr_render_tile_async(lr_doc* doc, const lr_tile_request* req,
                                      int64_t request_id, int64_t dart_port);
LR_API void      lr_cancel(int64_t request_id);
LR_API void      lr_free_pixels(int64_t pixels_address);

/* Synchronous cover thumbnail (call from a background isolate). Caller frees with lr_free_pixels.
 * A reflowable document that has not been laid out is laid out first at 400 x 600 pt, 12 pt. */
LR_API lr_status lr_render_cover(lr_doc* doc, int32_t max_w, int32_t max_h,
                                 int32_t* out_w, int32_t* out_h, int32_t* out_stride, int64_t* out_pixels);

/* ---------- text ---------- */
typedef struct {
  uint16_t ch;            /* UTF-16 code unit */
  int32_t  chapter;
  int32_t  offset;        /* UTF-16 offset within chapter text */
  float    x0, y0, x1, y1;/* glyph box in page points */
} lr_glyph;

typedef struct {
  int32_t   count;
  lr_glyph* glyphs;
  int32_t   image_block_count;
  float*    image_blocks; /* 4 floats per block: x0,y0,x1,y1 (page points) */
} lr_page_text;

LR_API lr_status lr_page_text_get(lr_doc* doc, int32_t page, lr_page_text* out);
LR_API void      lr_free_page_text(lr_page_text* text);

/* Plain text of [start, end) within one chapter, for recap/export. Caller frees with lr_free_string. */
LR_API lr_status lr_chapter_text_range(lr_doc* doc, int32_t chapter, int32_t start, int32_t end, char** out_utf8);
LR_API lr_status lr_chapter_length(lr_doc* doc, int32_t chapter, int32_t* out_len);
LR_API void      lr_free_string(char* s);

/* ---------- outline & search ---------- */
typedef struct { int32_t level; char* title; int32_t chapter; int32_t offset; } lr_outline_item;
typedef struct { int32_t count; lr_outline_item* items; } lr_outline;
LR_API lr_status lr_outline_get(lr_doc* doc, lr_outline* out);
LR_API void      lr_free_outline(lr_outline* outline);

typedef struct { int32_t chapter; int32_t start; int32_t end; } lr_hit;
typedef struct { int32_t count; lr_hit* hits; } lr_hits;
/* Case-insensitive. Stops after max_hits. Call from a background isolate. */
LR_API lr_status lr_search(lr_doc* doc, const char* utf8_query, int32_t max_hits, lr_hits* out);
LR_API void      lr_free_hits(lr_hits* hits);

#ifdef __cplusplus
}
#endif
#endif /* LIBREADER_H */
