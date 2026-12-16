# ADR 0014 — No sync: the laptop and the phone are independent (supersedes ADR 0013 and 0005)

**Status:** accepted · 2026-12-16 · owner decision

## Context
Sync was planned as Cloudflare R2 (ADR 0005), then as a Google Drive folder (ADR 0013). The owner decided against any sync:
the Android device and the laptop stay separate.

## Decision
Phase 8 is dropped. There is no sync engine, transport, credentials, device folder, merge across devices or "jump to the
other device's page". Each device keeps its own database. The phase numbers stay (9 Recap, 10 Polish) so nothing else is renumbered.
Recap becomes phone-only with no Windows display.

## Consequences
- Features F-SYN-01..05 and F-REC-04 are removed from `harness/features.json` (owner-approved).
- `packages/sync` is removed from the workspace.
- Left in the code, unused and harmless: the `hlc` and `deviceId` columns, the `sync_state` table (still holds the device id),
  the no-op `OpSink`, and the domain `mergeSessions`. Removing them would need a schema migration for no gain.
- Books are copied to each device by the owner. Notes and vocab can still be exported as Markdown to any folder; if the owner
  points that at a drive-synced folder, that is outside the app.
- If sync is ever wanted again, the old designs stay in ADR 0005 and 0013.
