# Module specs

One file per module. **Contracts first:** a module's public interface is written here (and in code as
abstract classes / headers) *before* it is implemented. An agent working on module X reads X's spec plus the
**interfaces** of its dependencies — never their implementation.

| Module | Status | Phase |
|---|---|---|
| [libreader](libreader.md) | FINAL | 0–1 |
| [reader_ffi](reader_ffi.md) | FINAL | 1 |
| [domain](domain.md) | FINAL (core + Phase 3–7 types) | 1–7 |
| [design_system](design_system.md) | FINAL | 2 |
| [data](data.md) | FINAL (Phase 3–7 repos) | 3–7 |
| [reader](reader.md) | FINAL | 3 |
| [indexer](indexer.md) | FINAL | 4 |
| [library](library.md) | FINAL | 4 |
| [annotations](annotations.md) | FINAL | 5 |
| [dictionary](dictionary.md) | FINAL | 6 |
| [stats](stats.md) | FINAL | 7 |
| [sync](sync.md) | DROPPED | 8 |
| [recap](recap.md) | DRAFT | 9 |

DRAFT specs are finalised at the start of their phase (the phase prompt in `/prompts.md`): interfaces may be refined, then frozen.
