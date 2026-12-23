import 'dart:convert';

import 'package:drift/drift.dart';

import 'models.dart';

/// Saves items as rows of JSON. Each change is one transaction, so a crash
/// can't leave half of it behind.
class Store {
  Store(QueryExecutor executor) : _db = _Db(executor);
  final _Db _db;

  Future<List<Item>> load() async {
    final rows = await _db
        .customSelect('SELECT kind, id, json FROM items ORDER BY rowid')
        .get();
    return [
      for (final row in rows)
        itemFromJson(
          row.read<String>('kind'),
          row.read<String>('id'),
          jsonDecode(row.read<String>('json')) as Map<String, Object?>,
        ),
    ];
  }

  Future<void> write({
    Iterable<Item> put = const [],
    Iterable<Item> remove = const [],
    bool clear = false,
  }) => _db.transaction(() async {
    if (clear) await _db.customStatement('DELETE FROM items');
    for (final item in remove) {
      await _db.customStatement('DELETE FROM items WHERE kind = ? AND id = ?', [
        item.table,
        item.id,
      ]);
    }
    for (final item in put) {
      await _db.customStatement(
        'INSERT INTO items (kind, id, json) VALUES (?, ?, ?) '
        'ON CONFLICT (kind, id) DO UPDATE SET json = excluded.json',
        [item.table, item.id, jsonEncode(item.toJson())],
      );
    }
  });

  Future<void> close() => _db.close();
}

class _Db extends GeneratedDatabase {
  _Db(super.executor);
  @override
  int get schemaVersion => 1;
  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) => customStatement(
      'CREATE TABLE items (kind TEXT NOT NULL, id TEXT NOT NULL, '
      'json TEXT NOT NULL, UNIQUE (kind, id))',
    ),
  );
}
