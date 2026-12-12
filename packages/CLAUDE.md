# packages/ — scoped rules

- Each package has a spec in `docs/modules/<name>.md`. Its public API is the contract; keep everything else private (`src/`).
- `domain` is pure Dart: no Flutter, no `dart:io`, no FFI. Everything else may depend on `domain`.
- Dependency direction: app → {design_system, reader_ffi, data, indexer, dictionary, sync, recap} → domain. No cycles.
- Each package has its own tests; `bash scripts/verify.sh --changed` runs only what you touched.
