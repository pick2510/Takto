// The remote timetable for phones: the web copy (test/fixtures/mini_web.sqlite)
// served over HTTP range requests from a fake server, compared with the
// downloaded pack, and reused from the disk cache when offline.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:wemlin/data/store/remote_timetable_io.dart';
import 'package:wemlin/data/timetable_db.dart';

const config = 'https://example.org/data/db/config.json';

void main() {
  late Uint8List file;
  late Directory cacheRoot;
  late TimetableDb local;
  var rangeRequests = 0;

  /// Serves the web copy as two chunks, honouring Range headers.
  MockClient server() {
    const chunk = 64 * 1024;
    return MockClient((req) async {
      final url = req.url.toString();
      if (url == config) {
        return http.Response(
          jsonEncode({
            'serverMode': 'chunked',
            'requestChunkSize': 1024,
            'databaseLengthBytes': file.length,
            'serverChunkSize': chunk,
            'urlPrefix': 'db.sqlite.',
            'suffixLength': 3,
            'cacheBust': 'test1',
          }),
          200,
        );
      }
      final m = RegExp(r'db\.sqlite\.(\d{3})$').firstMatch(url);
      if (m == null) return http.Response('not found', 404);
      final start = int.parse(m[1]!) * chunk;
      final data = file.sublist(start, (start + chunk).clamp(0, file.length));
      final r = RegExp(r'bytes=(\d+)-(\d+)').firstMatch(req.headers['Range'] ?? '')!;
      rangeRequests++;
      final from = int.parse(r[1]!), to = int.parse(r[2]!).clamp(0, data.length - 1);
      return http.Response.bytes(data.sublist(from, to + 1), 206);
    });
  }

  setUpAll(() async {
    sqfliteFfiInit();
    file = File('test/fixtures/mini_web.sqlite').readAsBytesSync();
    local = await TimetableDb.open(File('test/fixtures/mini.sqlite').absolute.path, factory: databaseFactoryFfi);
  });

  setUp(() async => cacheRoot = await Directory.systemTemp.createTemp('remote_tt'));
  tearDown(() => cacheRoot.delete(recursive: true));

  test('answers like the downloaded pack', () async {
    final remote = (await RemoteTimetable.open(cacheRoot: cacheRoot, client: server(), url: config))!;
    expect(remote.webLayout, isTrue);
    expect(remote.feedEnd, local.feedEnd);
    final from = DateTime(2026, 12, 8, 6), to = DateTime(2026, 12, 9, 2);
    for (final ref in ['ch:1:sloid:91000', 'ch:1:sloid:91001']) {
      String show(d) => '${d.line} ${d.destination} ${d.planned}';
      expect((await remote.departures(ref, from, to)).map(show), (await local.departures(ref, from, to)).map(show));
    }
    expect((await remote.search('zurich')).length, (await local.search('zurich')).length);
    final dep = (await remote.departures('ch:1:sloid:91000', from, to)).first;
    expect((await remote.trip(dep.offlineTrip!)).calls.length, (await local.trip(dep.offlineTrip!)).calls.length);
    await remote.close();
  });

  test('works offline from what was fetched before', () async {
    final online = (await RemoteTimetable.open(cacheRoot: cacheRoot, client: server(), url: config))!;
    final from = DateTime(2026, 12, 8, 6), to = DateTime(2026, 12, 8, 9);
    final before = await online.departures('ch:1:sloid:91000', from, to);
    await online.close();
    await Future<void>.delayed(const Duration(milliseconds: 100)); // blocks are written in the background

    rangeRequests = 0;
    final offline = MockClient((_) async => throw const SocketException('offline'));
    final cached = (await RemoteTimetable.open(cacheRoot: cacheRoot, client: offline, url: config))!;
    expect((await cached.departures('ch:1:sloid:91000', from, to)).length, before.length);
    expect(rangeRequests, 0);
    await cached.close();
  });
}
