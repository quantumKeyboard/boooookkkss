import 'dart:io';

import 'package:data/data.dart';
import 'package:data/src/database.dart' show debugDatabaseOf;
import 'package:test/test.dart';

/// Every table of DESIGN §11, as SQL names.
const _tables = {
  'books',
  'book_files',
  'watched_roots',
  'book_chapter_lengths',
  'shelves',
  'collections',
  'collection_books',
  'tags',
  'book_tags',
  'progress',
  'annotations',
  'sessions',
  'vocab',
  'recaps',
  'chunk_summaries',
  'layout_cache',
  'settings',
  'sync_state',
};

Future<Set<String>> _tableNames(AppDatabase db) async {
  final rows = await debugDatabaseOf(db)
      .customSelect(
        "SELECT name FROM sqlite_master WHERE type = 'table' "
        "AND name NOT LIKE 'sqlite_%'",
      )
      .get();
  return {for (final r in rows) r.read<String>('name')};
}

void main() {
  test('in memory: every DESIGN §11 table (and watched_roots) exists at schema version 4', () async {
    final db = AppDatabase.inMemory();
    addTearDown(db.close);
    expect(await _tableNames(db), _tables);
    expect(debugDatabaseOf(db).schemaVersion, 4);
  });

  test('a file database keeps its device id across opens', () async {
    final dir = await Directory.systemTemp.createTemp('bk_db');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/bk.sqlite';

    final first = await AppDatabase.open(path);
    final id = await debugDatabaseOf(first).deviceId();
    expect(id, matches(RegExp(r'^[0-9a-f-]{36}$')));
    await first.close();

    final second = await AppDatabase.open(path);
    addTearDown(second.close);
    expect(await debugDatabaseOf(second).deviceId(), id);
    expect(await _tableNames(second), _tables);
  });
}
