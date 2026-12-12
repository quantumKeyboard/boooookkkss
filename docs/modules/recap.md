# Module: recap — DRAFT (Phase 9, Android only)

```dart
abstract interface class RecapEngine {
  Future<bool> isAvailable();
  Future<void> ensureModel({void Function(double progress)? onProgress});
  Stream<String> summarise(String prompt, {int maxTokens});
  String get modelId;
}
```
Implementations: `LiteRtGemmaEngine` (flutter_gemma), `GeminiNanoEngine` (AICore, optional).
Pipeline per DESIGN §10; chunk cache; foreground service; progress + cancel; spoiler-safe cut-off.
Pin package and model versions at kickoff (they move fast).
