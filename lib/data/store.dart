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

  /// Everything that [act] writes is saved, or none of it.
  Future<void> together(Future<void> Function() act) => _db.transaction(act);

  Future<List<FamilyRow>> loadFamily() async {
    final rows = await _db
        .customSelect(
          'SELECT kind, id, json, who, dirty, gone FROM family ORDER BY rowid',
        )
        .get();
    return [
      for (final row in rows)
        FamilyRow(
          itemFromJson(
            row.read<String>('kind'),
            row.read<String>('id'),
            jsonDecode(row.read<String>('json')) as Map<String, Object?>,
            by: row.read<String>('who'),
          ),
          by: row.read<String>('who'),
          dirty: row.read<int>('dirty') == 1,
          gone: row.read<int>('gone') == 1,
        ),
    ];
  }

  /// This device's place in the family, with its key. Never in a backup.
  Future<Map<String, Object?>> loadLink() async {
    final row = await _db
        .customSelect('SELECT json FROM link WHERE id = 1')
        .getSingleOrNull();
    return row == null
        ? {}
        : jsonDecode(row.read<String>('json')) as Map<String, Object?>;
  }

  Future<void> writeFamily({
    Iterable<FamilyRow> rows = const [],
    Map<String, Object?>? link,
    bool clear = false,
  }) => _db.transaction(() async {
    if (clear) await _db.customStatement('DELETE FROM family');
    for (final row in rows) {
      await _db.customStatement(
        'INSERT INTO family (kind, id, json, who, dirty, gone) '
        'VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT (kind, id) DO UPDATE SET '
        'json = excluded.json, who = excluded.who, dirty = excluded.dirty, '
        'gone = excluded.gone',
        [
          row.item.table,
          row.item.id,
          jsonEncode(row.item.toJson()),
          row.by,
          row.dirty ? 1 : 0,
          row.gone ? 1 : 0,
        ],
      );
    }
    if (link != null) {
      await _db.customStatement(
        'INSERT OR REPLACE INTO link (id, json) VALUES (1, ?)',
        [jsonEncode(link)],
      );
    }
  });

  /// The automatic backup of this device, with its key. Never in a backup.
  Future<Map<String, Object?>> loadBackup() async {
    final row = await _db
        .customSelect('SELECT json FROM link WHERE id = 2')
        .getSingleOrNull();
    return row == null
        ? {}
        : jsonDecode(row.read<String>('json')) as Map<String, Object?>;
  }

  Future<void> writeBackup(Map<String, Object?> state) => _db.customStatement(
    'INSERT OR REPLACE INTO link (id, json) VALUES (2, ?)',
    [jsonEncode(state)],
  );

  /// The usage count of this device. Never in a backup.
  Future<Map<String, Object?>> loadUsage() async {
    final row = await _db
        .customSelect('SELECT json FROM link WHERE id = 3')
        .getSingleOrNull();
    return row == null
        ? {}
        : jsonDecode(row.read<String>('json')) as Map<String, Object?>;
  }

  Future<void> writeUsage(Map<String, Object?> state) => _db.customStatement(
    'INSERT OR REPLACE INTO link (id, json) VALUES (3, ?)',
    [jsonEncode(state)],
  );

  Future<void> close() => _db.close();
}

/// A shared item as this device knows it.
class FamilyRow {
  FamilyRow(
    this.item, {
    required this.by,
    this.dirty = false,
    this.gone = false,
  });
  final Item item;

  /// The member who last changed it.
  final String by;

  /// Changed here and not sent yet.
  bool dirty;

  /// Removed. The row stays, so an older copy can't bring it back.
  final bool gone;
}

class _Db extends GeneratedDatabase {
  _Db(super.executor);
  @override
  int get schemaVersion => 2;
  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) async {
      await customStatement(
        'CREATE TABLE items (kind TEXT NOT NULL, id TEXT NOT NULL, '
        'json TEXT NOT NULL, UNIQUE (kind, id))',
      );
      await _addFamily();
    },
    onUpgrade: (_, from, _) async {
      if (from < 2) await _addFamily();
    },
  );

  Future<void> _addFamily() async {
    await customStatement(
      'CREATE TABLE family (kind TEXT NOT NULL, id TEXT NOT NULL, '
      'json TEXT NOT NULL, who TEXT NOT NULL, dirty INTEGER NOT NULL, '
      'gone INTEGER NOT NULL, UNIQUE (kind, id))',
    );
    await customStatement(
      'CREATE TABLE link (id INTEGER PRIMARY KEY, json TEXT NOT NULL)',
    );
  }
}
