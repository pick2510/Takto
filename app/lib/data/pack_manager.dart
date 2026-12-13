/// Downloads, updates and removes the offline timetable pack.
library;

import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'store/pack_store.dart';
import 'timetable_db.dart';
import '../l10n/l10n.dart';

/// Where the manifest written by the pipeline is hosted.
/// Override at build time: `--dart-define=PACK_MANIFEST_URL=https://...`.
const defaultManifestUrl = String.fromEnvironment(
  'PACK_MANIFEST_URL',
  defaultValue: 'https://github.com/pick2510/Takto/releases/latest/download/manifest.json',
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
      _error = t.errPackUnreadable('$e');
      _state = PackState.error;
    }
    // Without a download, connect to the server copy in the background.
    if (_db == null) unawaited(_openRemote());
    notifyListeners();
  }

  DateTime? _lastAutoCheck;

  /// How often [autoUpdate] looks for a new pack; the manifest is a few hundred bytes.
  static const autoCheckInterval = Duration(hours: 6);

  /// Keeps an installed pack current without asking: at start and whenever the
  /// app comes back, at most every [autoCheckInterval], looks for a newer pack
  /// and installs it in the background, but only when [onWifi] says the phone is
  /// on Wi-Fi (a pack is about 30 MB). On mobile data the update waits and
  /// Settings offers it. The first download stays the user's decision.
  Future<void> autoUpdate({required Future<bool> Function() onWifi, DateTime? now}) async {
    final at = now ?? DateTime.now();
    if (!canDownload || _db == null || _state == PackState.downloading) return;
    final last = _lastAutoCheck;
    if (last != null && at.difference(last) < autoCheckInterval) return;
    _lastAutoCheck = at;
    await checkForUpdate();
    if (!updateAvailable || _db == null) return;
    if (!await onWifi()) return;
    await install();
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
      _error = t.errUpdateCheck(e is PackException ? e.message : t.noConnection);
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
        throw PackException(t.errChecksum);
      }
      await _db?.close();
      _db = null;
      _db = await _store.commit();
      await _closeRemote();
      _state = PackState.installed;
      _progress = 1;
    } catch (e) {
      await _store.discard();
      _error = t.errDownload('$e');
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
