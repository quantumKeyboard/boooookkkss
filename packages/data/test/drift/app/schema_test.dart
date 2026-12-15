// Schema verification: the database the code creates matches the dumped schema
// (drift_schemas/app/drift_schema_v<N>.json). When the schema changes: bump schemaVersion, dump the schema
// (`dart run drift_dev schema dump lib/src/database.dart drift_schemas/app/`), regenerate
// (`dart run drift_dev schema generate drift_schemas/app test/drift/app/generated/`) and add a migration test.
import 'package:data/src/database.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:test/test.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;
import 'generated/schema_v2.dart' as v2;
import 'generated/schema_v3.dart' as v3;

void main() {
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('the code creates exactly schema v4', () async {
    final connection = await verifier.startAt(4);
    final db = BkDatabase(connection);
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 4);
  });

  test('v1 migrates to v2 and keeps its rows', () async {
    final schema = await verifier.schemaAt(1);
    final old = v1.DatabaseAtV1(schema.newConnection());
    await old.customStatement(
      "INSERT INTO books (id, hlc, deleted, device_id, partial_hash, format, added_at, has_text_layer) "
      "VALUES ('b1', '', 0, 'd', 'h', 'epub', 1, 1)",
    );
    await old.customStatement(
      "INSERT INTO book_files (book_id, local_path, presence, size_bytes) "
      "VALUES ('b1', '/x.epub', 'local', 5)",
    );
    await old.close();

    final db = BkDatabase(schema.newConnection());
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 4);
    final file = await db.select(db.bookFiles).getSingle();
    expect(file.localPath, '/x.epub');
    expect(file.rootId, isNull);
    expect(file.mtimeMs, isNull);
    expect(await db.select(db.watchedRoots).get(), isEmpty);
  });

  test(
    'v2 migrates to v3: vocab rows keep their data and get a lemma',
    () async {
      final schema = await verifier.schemaAt(2);
      final old = v2.DatabaseAtV2(schema.newConnection());
      await old.customStatement(
        "INSERT INTO books (id, hlc, deleted, device_id, partial_hash, format, added_at, has_text_layer) "
        "VALUES ('b1', '', 0, 'd', 'h', 'epub', 1, 1)",
      );
      await old.customStatement(
        "INSERT INTO vocab (id, hlc, deleted, device_id, word, book_id, sentence, created_at) "
        "VALUES ('v1', '', 0, 'd', 'Running', 'b1', 'Running late.', 5)",
      );
      await old.close();

      final db = BkDatabase(schema.newConnection());
      addTearDown(db.close);
      await verifier.migrateAndValidate(db, 4);
      final row = await db.select(db.vocab).getSingle();
      expect(row.word, 'Running');
      expect(row.sentence, 'Running late.');
      expect(row.lemma, 'running');
      expect(row.chapter, isNull);
      expect(row.startOffset, isNull);
      expect(row.prefix, isNull);
    },
  );

  test(
    'v3 migrates to v4: sessions are kept and the lengths table exists',
    () async {
      final schema = await verifier.schemaAt(3);
      final old = v3.DatabaseAtV3(schema.newConnection());
      await old.customStatement(
        "INSERT INTO books (id, hlc, deleted, device_id, partial_hash, format, added_at, has_text_layer) "
        "VALUES ('b1', '', 0, 'd', 'h', 'epub', 1, 1)",
      );
      await old.customStatement(
        "INSERT INTO sessions (id, hlc, deleted, device_id, book_id, started_at, ended_at, active_seconds, chars_read) "
        "VALUES ('s1', '', 0, 'd', 'b1', 1, 2, 3, 4)",
      );
      await old.close();

      final db = BkDatabase(schema.newConnection());
      addTearDown(db.close);
      await verifier.migrateAndValidate(db, 4);
      expect((await db.select(db.sessions).getSingle()).activeSeconds, 3);
      expect(await db.select(db.bookChapterLengths).get(), isEmpty);
    },
  );
}
