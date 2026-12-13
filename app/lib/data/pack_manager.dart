/// Downloads, updates and removes the offline timetable pack.
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'store/pack_store.dart';
import 'timetable_db.dart';

/// Where the manifest written by the pipeline is hosted.
/// Override at build time: `--dart-define=PACK_MANIFEST_URL=https://...`.
const defaultManifestUrl = String.fromEnvironment(
  'PACK_MANIFEST_URL',
  defaultValue: 'https://github.com/pick2510/WemlinReloaded/releases/latest/download/manifest.json',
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
  PackManager({http.Client? client, this.manifestUrl = defaultManifestUrl, PackStore? store})
    : _http = client ?? http.Client(),
      _store = store ?? createPackStore();

  final http.Client _http;
  final String manifestUrl;
  final PackStore _store;

  TimetableDb? _db;
  PackInfo? _available;
  PackState _state = PackState.notInstalled;
  double _progress = 0;
  String? _error;

  /// The downloaded timetable (on the web: the one on the server).
  TimetableDb? get db => _db;

  /// Phones without a download read the timetable from the server as needed.
  TimetableDb? _remote;
  Future<TimetableDb?>? _remoteOpening;
  DateTime? _remoteFailedAt;

  /// True while the timetable comes from the server rather than a download.
  bool get usingRemote => _db == null && _remote != null;

  /// The timetable to query: the download, else the server copy. Tries to
  /// reach the server again (at most every 30 s) when it was unreachable.
  Future<TimetableDb?> timetable() async {
    if (_db != null) return _db;
    if (_remote != null) return _remote;
    final failed = _remoteFailedAt;
    if (failed != null && DateTime.now().difference(failed) < const Duration(seconds: 30)) return null;
    return _openRemote();
  }

  Future<TimetableDb?> _openRemote() => _remoteOpening ??= () async {
    try {
      _remote = await _store.openRemote();
    } catch (_) {
      _remote = null;
    }
    _remoteFailedAt = _remote == null ? DateTime.now() : null;
    _remoteOpening = null;
    notifyListeners();
    return _remote;
  }();

  Future<void> _closeRemote() async {
    final r = _remote;
    _remote = null;
    await r?.close();
  }

  /// False on the web, where the timetable is read from the server instead.
  bool get canDownload => _store.canDownload;
  PackInfo? get available => _available;
  PackState get state => _state;
  double get progress => _progress;
  String? get error => _error;

  bool get updateAvailable => _available != null && (_db == null || _available!.created.compareTo(_db!.created) > 0);

  /// Opens the installed pack, if any. Called at startup.
  Future<void> load() async {
    try {
      _db = await _store.open();
      if (_db != null) _state = PackState.installed;
    } catch (e) {
      _error = 'Installed timetable is unreadable: $e';
      _state = PackState.error;
    }
    // Without a download, connect to the server copy in the background.
    if (_db == null) unawaited(_openRemote());
    notifyListeners();
  }

  /// Fetches the manifest to learn whether a newer pack exists.
  Future<PackInfo?> checkForUpdate() async {
    try {
      final uri = Uri.base.resolve(manifestUrl);
      final res = await _http.get(uri).timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) throw PackException('HTTP ${res.statusCode}');
      final packs = PackInfo.fromManifest(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>, uri);
      _available = packs.firstOrNull;
      _error = null;
    } catch (e) {
      _error = 'Could not check for updates (${e is PackException ? e.message : 'no connection'}).';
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

    try {
      final res = await _http.send(http.Request('GET', info.url));
      if (res.statusCode != 200) throw PackException('HTTP ${res.statusCode}');
      final total = res.contentLength ?? info.size;
      var received = 0;
      final digestSink = _DigestSink();
      final hasher = sha256.startChunkedConversion(digestSink);
      await _store.stage(
        res.stream.map((chunk) {
          received += chunk.length;
          hasher.add(chunk);
          final pr = total > 0 ? received / total : 0.0;
          if (pr - _progress > 0.01) {
            _progress = pr;
            notifyListeners();
          }
          return chunk;
        }),
      );
      hasher.close();
      if (digestSink.value.toString() != info.sha256) {
        throw const PackException('checksum mismatch, download corrupted');
      }
      await _db?.close();
      _db = null;
      _db = await _store.commit();
      await _closeRemote();
      _state = PackState.installed;
      _progress = 1;
    } catch (e) {
      await _store.discard();
      _error = 'Download failed: $e';
      if (_db == null) {
        try {
          _db = await _store.open();
        } catch (_) {}
      }
      _state = _db != null ? PackState.installed : PackState.error;
    }
    notifyListeners();
  }

  Future<void> remove() async {
    await _db?.close();
    _db = null;
    await _store.delete();
    _state = PackState.notInstalled;
    unawaited(_openRemote());
    notifyListeners();
  }
}

class PackException implements Exception {
  const PackException(this.message);
  final String message;

  @override
  String toString() => message;
}

class _DigestSink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
