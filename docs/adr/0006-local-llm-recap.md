# ADR 0006 — On-device LLM for recaps (Android only)

**Status:** accepted · 2026-12-12

## Decision
`RecapEngine` abstraction with two implementations: Gemma via LiteRT-LM (`flutter_gemma`, primary, model downloaded
on demand) and Gemini Nano via AICore (used if available). Incremental chunked summarisation with permanent chunk cache.
Manual trigger, foreground service. Windows only displays synced recaps.

## Consequences
- No server, private. First recap of a long book can take minutes; later ones are seconds.
- Pin package/model versions at Phase 9 start; re-check device support then.
