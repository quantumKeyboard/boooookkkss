/// Where the database is downloaded from and how to recognise the right bytes.
final class WordNetManifest {
  const WordNetManifest({
    required this.url,
    required this.sha256,
    required this.size,
  });

  /// The `.gz` file's URL (a release asset of the project's repository).
  final String url;

  /// Lower-case hex sha256 of the `.gz` file.
  final String sha256;

  /// Size of the `.gz` in bytes (progress when the server sends no length; a sanity bound).
  final int size;

  /// The build `dart run tool/build_wordnet_db.dart --download` produces (it is reproducible: same bytes every
  /// time). Update `sha256` and `size` whenever the schema or the data changes, and re-upload the file.
  static const current = WordNetManifest(
    url: 'https://github.com/quantumKeyboard/boooookkkss/releases/download/data-wordnet-3.0/wordnet-3.0.db.gz',
    sha256: '7905a1ce0e8b5ed28cf5e4e037cadaa9372b396d979e6be375dd5f9b9875c177',
    size: 9981287,
  );
}
