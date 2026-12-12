# Module: indexer — DRAFT (Phase 4)

**Path:** `packages/indexer/` · **Depends on:** domain, data, reader_ffi

Background isolate: walk watched roots → each folder = shelf → partial hash → open with reader_ffi for metadata
→ cover WebP thumbnail → dominant colour (quantise cover to ~16 colours, pick most populous non-near-black/white)
→ upsert. Desktop: `watcher` for changes. Android: SAF tree URI (persisted permission), rescan on resume.
