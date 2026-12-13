// Automatic timetable updates: how often the app looks, and when it installs.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:takto/data/pack_manager.dart';
import 'package:takto/data/store/pack_store.dart';
import 'package:takto/data/timetable_db.dart';

/// A pack store with the test fixture installed (created 2026-12-13T11:57:03Z).
class FakeStore extends PackStore {
  int staged = 0;

  Future<TimetableDb> _fixture() =>
      TimetableDb.open(File('test/fixtures/mini.sqlite').absolute.path, factory: databaseFactoryFfi);

  @override
  Future<TimetableDb?> open() => _fixture();
  @override
  Future<void> stage(Stream<List<int>> gzipped) async {
    await gzipped.drain<void>();
    staged++;
  }

  @override
  Future<TimetableDb> commit() => _fixture();
  @override
  Future<void> discard() async {}
  @override
  Future<void> delete() async {}
}

void main() {
  setUpAll(sqfliteFfiInit);

  final pack = utf8.encode('pack bytes');
  late int manifestRequests;

  /// The release's manifest says the pack was built at [created].
  PackManager manager(FakeStore store, String created) {
    manifestRequests = 0;
    final client = MockClient((req) async {
      if (req.url.path.endsWith('manifest.json')) {
        manifestRequests++;
        return http.Response(
          jsonEncode({
            'created': created,
            'packs': [
              {
                'id': 'ch',
                'name': 'Schweiz',
                'url': 'switzerland.sqlite.gz',
                'size': pack.length,
                'sha256': '${sha256.convert(pack)}',
                'feed_start': '20261213',
                'feed_end': '20271211',
              },
            ],
          }),
          200,
        );
      }
      return http.Response.bytes(pack, 200);
    });
    return PackManager(client: client, store: store, manifestUrl: 'https://example.org/manifest.json');
  }

  final now = DateTime(2026, 12, 14, 8);
  Future<bool> wifi() async => true;
  Future<bool> mobile() async => false;

  test('a newer pack is installed on Wi-Fi', () async {
    final store = FakeStore();
    final packs = manager(store, '2026-12-14T04:40:00Z');
    await packs.load();
    await packs.autoUpdate(onWifi: wifi, now: now);
    expect(store.staged, 1);
    expect(packs.state, PackState.installed);
  });

  test('on mobile data the update waits (Settings offers it)', () async {
    final store = FakeStore();
    final packs = manager(store, '2026-12-14T04:40:00Z');
    await packs.load();
    await packs.autoUpdate(onWifi: mobile, now: now);
    expect(store.staged, 0);
    expect(packs.updateAvailable, isTrue);
  });

  test('the same pack is not downloaded again', () async {
    final store = FakeStore();
    final packs = manager(store, '2026-12-13T11:57:03Z');
    await packs.load();
    await packs.autoUpdate(onWifi: wifi, now: now);
    expect(manifestRequests, 1);
    expect(store.staged, 0);
  });

  test('the manifest is asked at most every 6 hours', () async {
    final packs = manager(FakeStore(), '2026-12-13T11:57:03Z');
    await packs.load();
    await packs.autoUpdate(onWifi: wifi, now: now);
    await packs.autoUpdate(onWifi: wifi, now: now.add(const Duration(hours: 5)));
    expect(manifestRequests, 1);
    await packs.autoUpdate(onWifi: wifi, now: now.add(const Duration(hours: 6)));
    expect(manifestRequests, 2);
  });

  test('without an installed pack nothing is downloaded: the first download is the user\'s choice', () async {
    final store = _EmptyStore();
    final packs = manager(store, '2026-12-14T04:40:00Z');
    await packs.load();
    await packs.autoUpdate(onWifi: wifi, now: now);
    expect(manifestRequests, 0);
    expect(store.staged, 0);
  });
}

class _EmptyStore extends FakeStore {
  @override
  Future<TimetableDb?> open() async => null;
}
