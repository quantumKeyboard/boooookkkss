// Schema verification: the database the code creates matches the dumped schema
// (drift_schemas/app/drift_schema_v1.json). When the schema changes: bump schemaVersion, run
// `dart run drift_dev make-migrations`, and add a migration test from v1.
import 'package:data/src/database.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:test/test.dart';

import 'generated/schema.dart';

void main() {
  late SchemaVerifier verifier;

  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('the code creates exactly schema v1', () async {
    final connection = await verifier.startAt(1);
    final db = BkDatabase(connection);
    addTearDown(db.close);
    await verifier.migrateAndValidate(db, 1);
  });
}
