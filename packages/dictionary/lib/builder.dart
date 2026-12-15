/// Builds the WordNet SQLite database (used by `tool/build_wordnet_db.dart` and the tests).
library;

export 'src/builder/build_db.dart' show buildWordNetDb, wordNetDbSchemaVersion;
export 'src/builder/wordnet_files.dart'
    show
        WordNetFormatException,
        RawAntonym,
        RawSynset,
        parseDataLine,
        parseExceptionLine,
        parseIndexLine,
        normaliseLemma;
