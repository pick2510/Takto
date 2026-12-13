import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:sqflite_common/sqlite_api.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../timetable_db.dart';
import 'pack_store.dart';

PackStore createPackStore() => WebPackStore();

/// Keeps the pack in the browser's storage (IndexedDB), through SQLite
/// compiled to WebAssembly (web/sqlite3.wasm, web/sqflite_sw.js).
class WebPackStore implements PackStore {
  static const _name = 'switzerland.sqlite';
  final DatabaseFactory _factory = databaseFactoryFfiWeb;
  BytesBuilder? _staged;

  @override
  Future<TimetableDb?> open() async {
    if (!await _factory.databaseExists(_name)) return null;
    return TimetableDb.open(_name, factory: _factory);
  }

  @override
  Future<void> stage(Stream<List<int>> gzipped) async {
    final b = BytesBuilder(copy: false);
    await gzipped.forEach(b.add);
    _staged = b;
  }

  @override
  Future<TimetableDb> commit() async {
    final bytes = const GZipDecoder().decodeBytes(_staged!.takeBytes());
    _staged = null;
    await _factory.writeDatabaseBytes(_name, bytes);
    return TimetableDb.open(_name, factory: _factory);
  }

  @override
  Future<void> discard() async => _staged = null;

  @override
  Future<void> delete() => _factory.deleteDatabase(_name);
}
