# Domain Docs

How the engineering skills should consume this repo's domain documentation when exploring the codebase.

This repo is **single-context**: the glossary is **`docs/CONTEXT.md`** (this repo's name for `GLOSSARY.md`), and ADRs live in **`docs/adr/`**.

## Before exploring, read these

- **`docs/CONTEXT.md`**: the glossary. Use its words exactly.
- **`docs/adr/`**: read the ADRs that touch the area you're about to work in.
- **`docs/modules/<module>.md`**: the contract for each module. Specs marked FINAL are not edited without a ticket that allows it.
- **`docs/DESIGN.md`**: the product and architecture design (FINAL).

## File structure

```
/
├── docs/
│   ├── CONTEXT.md        ← glossary
│   ├── DESIGN.md
│   ├── adr/              ← 0001-flutter.md, 0002-mupdf-agpl.md, …
│   └── modules/          ← per-module contracts
├── app/
├── packages/
└── native/
```

## Use the glossary's vocabulary

When your output names a domain concept (in a ticket title, a refactor proposal, a hypothesis, a test name), use the term as defined in `docs/CONTEXT.md`. Don't drift to synonyms.

If the concept you need isn't in the glossary yet, either you're inventing language the project doesn't use (reconsider) or there's a real gap: add the term to `docs/CONTEXT.md` in the same commit, as that file asks.

## Flag ADR conflicts

If your output contradicts an existing ADR, surface it explicitly rather than silently overriding:

> _Contradicts ADR-0004 (text anchors), but worth reopening because…_

ADRs are FINAL contracts here: a change goes to `harness/proposals/`, not into the ADR.
