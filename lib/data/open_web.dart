import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
import 'package:sqlite3/wasm.dart';

/// SQLite in the browser, kept in IndexedDB. Use one tab at a time.
Future<QueryExecutor> openExecutor() async {
  final sqlite = await WasmSqlite3.loadFromUrl(
    Uri.base.resolve('sqlite3.wasm'),
  );
  final files = await IndexedDbFileSystem.open(dbName: 'budget-tracker');
  sqlite.registerVirtualFileSystem(files, makeDefault: true);
  return WasmDatabase(
    sqlite3: sqlite,
    path: '/budget.sqlite',
    fileSystem: files,
  );
}
