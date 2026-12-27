import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:sqflite_common_ffi/sqflite_ffi.dart' as ffi;

import '../timetable_db.dart';
import 'pack_store.dart';
import 'remote_timetable_io.dart';

/// SQLite of the system on phones and the Mac; the bundled one on Linux and Windows.
sqflite.DatabaseFactory get _factory =>
    Platform.isLinux || Platform.isWindows ? ffi.databaseFactoryFfi : sqflite.databaseFactory;

PackStore createPackStore() => FilePackStore(null, getApplicationCacheDirectory);

/// Keeps the pack as `<app support>/timetable/switzerland.sqlite`.
class FilePackStore implements PackStore {
  /// Without [remoteCache], no timetable is read from the server (tests).
  FilePackStore([Future<Directory> Function()? dir, this._remoteCache]) : _dir = dir ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _dir;
  final Future<Directory> Function()? _remoteCache;

  @override
  Future<TimetableDb?> openRemote() async {
    final cache = _remoteCache;
    if (cache == null) return null;
    return RemoteTimetable.open(cacheRoot: await cache());
  }

  @override
  bool get canDownload => true;

  Future<File> _file() async => File(p.join((await _dir()).path, 'timetable', 'switzerland.sqlite'));
  Future<File> _tmp() async => File('${(await _file()).path}.download');

  @override
  Future<TimetableDb?> open() async {
    final f = await _file();
    if (!await f.exists()) return null;
    return TimetableDb.open(f.path, factory: _factory);
  }

  @override
  Future<void> stage(Stream<List<int>> gzipped) async {
    final tmp = await _tmp();
    await tmp.parent.create(recursive: true);
    await gzipped.transform(gzip.decoder).pipe(tmp.openWrite());
  }

  @override
  Future<TimetableDb> commit() async {
    final target = await _file();
    await (await _tmp()).rename(target.path);
    return TimetableDb.open(target.path, factory: _factory);
  }

  @override
  Future<void> discard() async {
    final tmp = await _tmp();
    if (await tmp.exists()) await tmp.delete();
  }

  @override
  Future<void> delete() async {
    final f = await _file();
    if (await f.exists()) await f.delete();
  }
}
