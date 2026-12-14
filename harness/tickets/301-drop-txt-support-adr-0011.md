---
id: 301
title: "Drop TXT support (ADR 0011)"
phase: 3
type: chore
status: in-progress
labels: [reader, docs]
milestone: M3
blocked_by: []
features: [F-RDR-05]
modules: [reader, domain]
---

# 301 · Drop TXT support (ADR 0011)

## Goal
Record the owner's decision to drop TXT before anchors are persisted.

## Read first
- docs/adr/0011-drop-txt.md
- docs/adr/0009-continuous-layout.md (Consequences)

## Tasks
- [ ] DESIGN §3: TXT moves out of 'To verify' into a 'Not supported' line citing ADR 0011 (allowed edit: ADR 0011).
- [ ] ADR 0009 Consequences: mark the TXT follow-up closed by ADR 0011.
- [ ] A `refuseUnsupported(DocInfo)` check for the reader (used by T306) that throws a typed error for `BookFormat.txt`; unit test.
- [ ] harness/reviews/OWNER_TODO.md: tick the TXT decision.

## Acceptance
- DESIGN §3 and ADR 0009 say TXT is not supported, and why.
- Opening a `.txt` gives a typed 'not supported' error (test).

## Verify
```bash
bash scripts/verify.sh --changed
```

## Out of scope
- Indexer skipping .txt (Phase 4).
