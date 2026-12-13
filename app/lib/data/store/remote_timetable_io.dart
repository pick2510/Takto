/// The timetable read from the web server as needed, for phones without the
/// downloaded pack. It is the same copy the web version uses
/// (pipeline/make_web_db.py, published on GitHub Pages), queried with SQLite.
///
/// SQLite reads its pages through [_RemoteVfs], which serves them from a
/// block cache. A read of a block that is not cached yet fails; the query is
/// then retried after the missing blocks (and the next one, for compressed
/// blocks that span several pages) have been fetched with HTTP range
/// requests. Fetched blocks are kept on disk, so boards opened before also
/// work without a connection.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../timetable_db.dart';

/// Where the web copy's config.json is published. Override at build time:
/// `--dart-define=REMOTE_TIMETABLE_URL=https://...`.
const remoteTimetableUrl = String.fromEnvironment(
  'REMOTE_TIMETABLE_URL',
  defaultValue: 'https://pick2510.github.io/WemlinReloaded/data/db/config.json',
);

const _blockSize = 16 * 1024;
const _maxRounds = 40;

class RemoteTimetable {
  /// Opens the remote timetable, or returns null when neither the server nor a
  /// cached copy of its description is reachable.
  static Future<TimetableDb?> open({required Directory cacheRoot, http.Client? client, String? url}) async {
    final httpClient = client ?? http.Client();
    final configUrl = Uri.parse(url ?? remoteTimetableUrl);
    final root = Directory(p.join(cacheRoot.path, 'remote_timetable'));
    await root.create(recursive: true);
    final saved = File(p.join(root.path, 'config.json'));

    Map<String, Object?> config;
    try {
      final res = await httpClient.get(configUrl).timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      config = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, Object?>;
      await saved.writeAsString(jsonEncode(config));
    } catch (_) {
      // Offline: carry on with what was cached last time.
      if (!await saved.exists()) return null;
      config = jsonDecode(await saved.readAsString()) as Map<String, Object?>;
    }

    final version = (config['cacheBust'] as String?) ?? 'current';
    final dir = Directory(p.join(root.path, version));
    await dir.create(recursive: true);
    // Blocks of older timetables are of no use any more.
    for (final old in root.listSync().whereType<Directory>()) {
      if (p.basename(old.path) != version) await old.delete(recursive: true);
    }

    final cache = _BlockCache(
      dir: dir,
      client: httpClient,
      prefix: configUrl.resolve(config['urlPrefix'] as String),
      length: config['databaseLengthBytes'] as int,
      chunkSize: config['serverChunkSize'] as int,
      suffixLength: config['suffixLength'] as int,
    );
    final vfs = _RemoteVfs('wemlin-remote-$version', cache);
    sqlite3.registerVirtualFileSystem(vfs);
    final source = _RemoteSource(cache, () {
      return sqlite3.open('file:timetable?immutable=1', vfs: vfs.name, uri: true, mode: OpenMode.readOnly);
    }, onClose: () => sqlite3.unregisterVirtualFileSystem(vfs));
    try {
      return await TimetableDb.fromSource(source);
    } catch (_) {
      await source.close();
      return null;
    }
  }
}

/// The database file in [_blockSize] blocks: in memory, on disk, or fetched.
class _BlockCache {
  _BlockCache({
    required this.dir,
    required this.client,
    required this.prefix,
    required this.length,
    required this.chunkSize,
    required this.suffixLength,
  }) : _onDisk = {for (final f in dir.listSync().whereType<File>()) ?int.tryParse(p.basename(f.path))};

  final Directory dir;
  final http.Client client;
  final Uri prefix;
  final int length;
  final int chunkSize;
  final int suffixLength;

  final Map<int, Uint8List> _memory = {};
  final Set<int> _onDisk;

  /// Blocks a read needed but did not find, collected for the next fetch.
  final Set<int> missing = {};

  int get blockCount => (length + _blockSize - 1) ~/ _blockSize;

  Uint8List? block(int i) {
    final b = _memory[i];
    if (b != null) return b;
    if (_onDisk.contains(i)) {
      try {
        return _memory[i] = File(p.join(dir.path, '$i')).readAsBytesSync();
      } catch (_) {
        _onDisk.remove(i);
      }
    }
    return null;
  }

  /// Fetches the missing blocks and the one after each (compressed blocks and
  /// B-tree neighbours usually continue there), in parallel.
  Future<void> fetchMissing() async {
    final wanted = <int>{
      for (final i in missing) ...[i, i + 1],
    }.where((i) => i < blockCount && block(i) == null);
    missing.clear();
    // Group consecutive blocks within one server chunk into a single request.
    final sorted = wanted.toList()..sort();
    final runs = <List<int>>[];
    for (final i in sorted) {
      final run = runs.isEmpty ? null : runs.last;
      if (run != null &&
          run.last == i - 1 &&
          (run.first * _blockSize) ~/ chunkSize == (i * _blockSize) ~/ chunkSize &&
          run.length < 8) {
        run.add(i);
      } else {
        runs.add([i]);
      }
    }
    await Future.wait(runs.map(_fetchRun));
  }

  /// A range request, retried twice: GitHub Pages now and then answers 503.
  Future<http.Response> _get(Uri url, String range) async {
    for (var attempt = 0; ; attempt++) {
      try {
        final res = await client
            .get(
              url,
              headers: {
                'Range': range,
                // With gzip, GitHub Pages applies the range to the compressed file.
                'Accept-Encoding': 'identity',
              },
            )
            .timeout(const Duration(seconds: 15));
        if (res.statusCode == 206 || res.statusCode == 200) return res;
        if (res.statusCode < 500 || attempt >= 2) throw HttpException('HTTP ${res.statusCode} for $url');
      } on TimeoutException {
        if (attempt >= 2) rethrow;
      }
      await Future<void>.delayed(Duration(milliseconds: 300 * (attempt + 1)));
    }
  }

  Future<void> _fetchRun(List<int> run) async {
    final start = run.first * _blockSize;
    final end = (run.last + 1) * _blockSize < length ? (run.last + 1) * _blockSize : length;
    final chunk = start ~/ chunkSize;
    final url = Uri.parse('$prefix${chunk.toString().padLeft(suffixLength, '0')}');
    final from = start - chunk * chunkSize;
    final res = await _get(url, 'bytes=$from-${end - chunk * chunkSize - 1}');
    // A server that ignores Range sends the whole chunk.
    final bytes = res.statusCode == 200 ? Uint8List.sublistView(res.bodyBytes, from) : res.bodyBytes;
    for (final (k, i) in run.indexed) {
      final lo = k * _blockSize;
      if (lo >= bytes.length) break;
      final hi = lo + _blockSize < bytes.length ? lo + _blockSize : bytes.length;
      final data = Uint8List.fromList(bytes.sublist(lo, hi));
      _memory[i] = data;
      unawaited(File(p.join(dir.path, '$i')).writeAsBytes(data).then((_) => _onDisk.add(i), onError: (_) {}));
    }
  }
}

final class _RemoteVfs extends BaseVirtualFileSystem {
  _RemoteVfs(String name, this.cache) : super(name: name);
  final _BlockCache cache;

  @override
  XOpenResult xOpen(Sqlite3Filename path, int flags) =>
      (outFlags: SqlFlag.SQLITE_OPEN_READONLY, file: _RemoteFile(cache));

  @override
  int xAccess(String path, int flags) => 0; // no journal or WAL files exist

  @override
  void xDelete(String path, int syncDir) {}

  @override
  String xFullPathName(String path) => path;

  @override
  void xSleep(Duration duration) {}
}

class _RemoteFile extends BaseVfsFile {
  _RemoteFile(this.cache);
  final _BlockCache cache;

  @override
  int readInto(Uint8List buffer, int offset) {
    var done = 0;
    var gap = false;
    while (done < buffer.length && offset + done < cache.length) {
      final pos = offset + done;
      final i = pos ~/ _blockSize;
      final b = cache.block(i);
      final n = (buffer.length - done).clamp(0, _blockSize - pos % _blockSize);
      if (b == null) {
        cache.missing.add(i);
        gap = true;
      } else {
        buffer.setRange(done, done + n, b, pos % _blockSize);
      }
      done += n;
    }
    if (gap) throw const VfsException(SqlError.SQLITE_IOERR);
    return done;
  }

  @override
  int xFileSize() => cache.length;

  @override
  void xClose() {}

  @override
  void xWrite(Uint8List buffer, int fileOffset) => throw const VfsException(SqlError.SQLITE_READONLY);

  @override
  void xTruncate(int size) => throw const VfsException(SqlError.SQLITE_READONLY);

  @override
  void xSync(int flags) {}

  @override
  void xLock(int mode) {}

  @override
  void xUnlock(int mode) {}

  @override
  int xCheckReservedLock() => 0;
}

class _RemoteSource implements SqlSource {
  _RemoteSource(this.cache, this._connect, {required this.onClose});
  final _BlockCache cache;
  final Database Function() _connect;
  final void Function() onClose;
  Database? _db;

  @override
  Future<List<Map<String, Object?>>> query(String sql, [List<Object?> args = const []]) async {
    for (var round = 0; ; round++) {
      cache.missing.clear();
      try {
        final db = _db ??= _connect();
        final rs = db.select(sql, args);
        return [for (final row in rs) Map<String, Object?>.of(row)];
      } on SqliteException {
        if (cache.missing.isEmpty || round >= _maxRounds) rethrow;
        // A failed read can leave SQLite's view of the file inconsistent; start afresh.
        _db?.close();
        _db = null;
        await cache.fetchMissing();
      }
    }
  }

  @override
  Future<void> close() async {
    _db?.close();
    _db = null;
    onClose();
  }
}
