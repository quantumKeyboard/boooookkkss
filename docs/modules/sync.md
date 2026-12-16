# Module: sync — DRAFT (Phase 8)

Spec of record: DESIGN §9 and ADR 0013 (drive-synced folder; R2 is dropped). To finalise at Phase 8 kickoff.

- **Transport interface** (the only IO): list a directory, read a file, write a file atomically (temp name then rename),
  delete own file. Implementations: `DesktopFolder` (dart:io), `SafFolder` (Android document tree). A fake in tests.
- **Op log writer**: gzip JSONL, `<device>/ops/<seq:09d>.jsonl.gz`, monotonically increasing `seq`, one writer. Each file
  carries a checksum line; readers skip files that fail it and retry later.
- **Reader**: lists the other device folders, merges files with `seq` above the stored cursor (cursor per device),
  ignores names that are not `<seq>.jsonl.gz` (conflict copies, temp files), idempotent.
- **Merge** into drift with the domain merge rules (DESIGN §9.3); ops name books by partial hash.
- **Own snapshot** compaction of a device's own old ops; readers accept ops or snapshots.
- **Exports**: the Markdown notes/vocab/recaps already written by the annotations and dictionary modules go into the
  device folder when a synced folder is set.
- **Settings**: choose the folder, test it (write, read back, delete a probe file; list other device folders and their
  `device.json` `updatedAt`).
- **Tests**: property tests (random op orders converge); a drive simulator over temp directories (late, partial and
  out-of-order files, conflict-copy names, two writers by mistake); the no-op cycle reads no file.
