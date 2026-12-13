/// Downloads, updates and removes the offline timetable pack.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'timetable_db.dart';

/// Where the manifest written by the pipeline is hosted.
/// Override at build time: `--dart-define=PACK_MANIFEST_URL=https://...`.
const defaultManifestUrl = String.fromEnvironment(
  'PACK_MANIFEST_URL',
  defaultValue: 'https://github.com/pick2510/wemlin-reloaded/releases/latest/download/manifest.json',
);

class PackInfo {
  const PackInfo({
    required this.id,
    required this.name,
    required this.url,
    required this.size,
    required this.rawSize,
    required this.sha256,
    required this.feedStart,
    required this.feedEnd,
    required this.created,
  });

  final String id;
  final String name;
  final Uri url;
  final int size;
  final int rawSize;
  final String sha256;
  final DateTime feedStart;
  final DateTime feedEnd;
  final String created;

  static List<PackInfo> fromManifest(Map<String, dynamic> m, Uri manifestUrl) => [
    for (final j in (m['packs'] as List).cast<Map<String, dynamic>>())
      PackInfo(
        id: j['id'] as String,
        name: j['name'] as String,
        // Relative URLs are resolved against the manifest location.
        url: manifestUrl.resolve(j['url'] as String),
        size: j['size'] as int,
        rawSize: (j['raw_size'] as int?) ?? 0,
        sha256: j['sha256'] as String,
        feedStart: parseYmd(j['feed_start'] as String),
        feedEnd: parseYmd(j['feed_end'] as String),
        created: m['created'] as String? ?? '',
      ),
  ];
}

enum PackState { notInstalled, installed, downloading, error }

class PackManager extends ChangeNotifier {
  PackManager({http.Client? client, this.manifestUrl = defaultManifestUrl, Future<Directory> Function()? dir})
    : _http = client ?? http.Client(),
      _dir = dir ?? getApplicationSupportDirectory;

  final http.Client _http;
  final String manifestUrl;
  final Future<Directory> Function() _dir;

  TimetableDb? _db;
  PackInfo? _available;
  PackState _state = PackState.notInstalled;
  double _progress = 0;
  String? _error;

  TimetableDb? get db => _db;
  PackInfo? get available => _available;
  PackState get state => _state;
  double get progress => _progress;
  String? get error => _error;

  bool get updateAvailable => _available != null && (_db == null || _available!.created.compareTo(_db!.created) > 0);

  Future<File> _file() async => File(p.join((await _dir()).path, 'timetable', 'switzerland.sqlite'));

  /// Opens the installed pack, if any. Called at startup.
  Future<void> load() async {
    final f = await _file();
    if (!await f.exists()) return;
    try {
      _db = await TimetableDb.open(f.path);
      _state = PackState.installed;
    } catch (e) {
      _error = 'Installed timetable is unreadable: $e';
      _state = PackState.error;
    }
    notifyListeners();
  }

  /// Fetches the manifest to learn whether a newer pack exists.
  Future<PackInfo?> checkForUpdate() async {
    try {
      final uri = Uri.parse(manifestUrl);
      final res = await _http.get(uri).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      final packs = PackInfo.fromManifest(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>, uri);
      _available = packs.firstOrNull;
      _error = null;
    } catch (e) {
      _error = 'Could not check for updates (${e is HttpException ? e.message : 'no connection'}).';
    }
    notifyListeners();
    return _available;
  }

  /// Downloads and installs the latest pack, replacing the current one.
  Future<void> install() async {
    if (_state == PackState.downloading) return;
    final info = _available ?? await checkForUpdate();
    if (info == null) return;
    _state = PackState.downloading;
    _progress = 0;
    _error = null;
    notifyListeners();

    final target = await _file();
    await target.parent.create(recursive: true);
    final tmp = File('${target.path}.download');
    try {
      final res = await _http.send(http.Request('GET', info.url));
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      final total = res.contentLength ?? info.size;
      var received = 0;
      final digestSink = _DigestSink();
      final hasher = sha256.startChunkedConversion(digestSink);
      final out = tmp.openWrite();
      await res.stream
          .map((chunk) {
            received += chunk.length;
            hasher.add(chunk);
            final pr = total > 0 ? received / total : 0.0;
            if (pr - _progress > 0.01) {
              _progress = pr;
              notifyListeners();
            }
            return chunk;
          })
          .transform(gzip.decoder)
          .pipe(out);
      hasher.close();
      if (digestSink.value.toString() != info.sha256) {
        throw const FormatException('checksum mismatch, download corrupted');
      }
      await _db?.close();
      _db = null;
      await tmp.rename(target.path);
      _db = await TimetableDb.open(target.path);
      _state = PackState.installed;
      _progress = 1;
    } catch (e) {
      if (await tmp.exists()) await tmp.delete();
      _error = 'Download failed: $e';
      _state = _db != null ? PackState.installed : PackState.error;
      if (_db == null && await target.exists()) {
        try {
          _db = await TimetableDb.open(target.path);
          _state = PackState.installed;
        } catch (_) {}
      }
    }
    notifyListeners();
  }

  Future<void> remove() async {
    await _db?.close();
    _db = null;
    final f = await _file();
    if (await f.exists()) await f.delete();
    _state = PackState.notInstalled;
    notifyListeners();
  }
}

class _DigestSink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
