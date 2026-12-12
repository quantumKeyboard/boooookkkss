# Module: sync — DRAFT (Phase 8)

S3-compatible client (SigV4) against R2. Op log writer (gzip JSONL, per-device prefix, monotonically increasing seq),
reader (list since cursor), merge into drift using domain merge rules, snapshot compaction (owner device = whichever
compacts first; snapshots are idempotent). Book upload: multipart, resumable, content-addressed; lazy download; pin shelf.
Remove-from-device vs cloud delete (30-day grace). Fake S3 server in tests.
