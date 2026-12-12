# Module: dictionary + vault — DRAFT (Phase 6)

WordNet → prebuilt SQLite (`tool/build_wordnet_db.dart`, licence file included). Lookup API:
`Future<Entry?> lookup(String word)` with lemmatisation (WordNet morphy rules). Android download-on-first-use with checksum.
Vault cards; dotted underline overlay for saved words (set lookup per visible page); Obsidian export: one note per word linking `[[Book Title]]`.
