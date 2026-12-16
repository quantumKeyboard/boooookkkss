# ADR 0013 — Sync through a drive-synced folder (supersedes ADR 0005)

**Status:** superseded by [ADR 0014](0014-no-sync.md) · 2026-12-16 (accepted earlier the same day)

## Context
ADR 0005 chose a private Cloudflare R2 bucket (S3 API, credentials in secure storage) mainly because an app that talks to
Google Drive needs OAuth on two platforms. The owner now keeps a Google Drive folder that a drive client keeps identical
on the laptop and the phone, with the book library inside it, and runs an agent next to the original library
(`D:\Books`) that can organise those files. If the drive client moves the files, the app needs no network code at all.

## Decision
Sync is a plain folder (DESIGN §9): `books/<shelf>/...` shared and read-only for the app, plus one **device folder per
device** (`laptop/`, `phone/`) that only that device writes. A device folder holds `device.json`, its op log
(`ops/<seq>.jsonl.gz`) and the human-readable Markdown exports (notes, vocab, recaps). The merge model of ADR 0005 is
kept unchanged: per-device logs, HLC timestamps, conflict-free rules, tombstones. Only the transport changes, from S3 calls
to files in a directory.

## Consequences
- No bucket, credentials, S3/SigV4 client, multipart upload, lazy download service, cloud delete or 30-day grace. Features
  F-SYN-01..04 and F-REC-04 are reworded accordingly (ids and `passes` unchanged).
- The app database is never put in the synced folder. Only op files and exports are.
- Single writer per file means the drive client cannot create conflict copies; the reader ignores any file that looks
  like one and skips incomplete files until the drive client has finished delivering them.
- **Android is the risk.** The Drive app is online-only: the app can reach the folder through the Drive document provider
  (SAF), which may be slow for ~1,000 books and needs "available offline", or through a folder-sync app that mirrors Drive
  to a local folder. Phase 8 starts with a spike on the real phone before building on either (the Android library code
  already mirrors a SAF tree and copies a book when it is opened).
- Latency is the drive client's: a change appears on the other device when Drive has delivered the file. The app never
  waits for it.
- Books are named by partial hash in ops, so a book kept both in `D:\Books` and in the Drive folder is one book.
- The orchestrator agent may reorganise `books/` and read device folders; it must not edit `ops/` or another device's
  folder.
- R2 stays a possible later transport, since the engine only needs list / read / write / rename on a folder.
