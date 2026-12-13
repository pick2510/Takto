import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import '../timetable_db.dart';
import 'pack_store.dart';

PackStore createPackStore() => RemotePackStore();

/// Where the web build finds the timetable (written by pipeline/make_web_db.py).
const webDbConfig = 'data/db/config.json';

/// The web version does not download the timetable: SQLite runs in the browser
/// and reads only the pages a query needs from the copy on the web server
/// (web/wemlin_db.js, sql.js-httpvfs).
class RemotePackStore implements PackStore {
  @override
  bool get canDownload => false;

  @override
  Future<TimetableDb?> open() async {
    await _wemlinDb.callMethod<JSPromise<JSAny?>>('open'.toJS, webDbConfig.toJS).toDart;
    return TimetableDb.fromSource(_HttpvfsSource());
  }

  @override
  Future<void> stage(Stream<List<int>> gzipped) => throw UnsupportedError('The web version reads the timetable online');

  @override
  Future<TimetableDb> commit() => throw UnsupportedError('The web version reads the timetable online');

  @override
  Future<void> discard() async {}

  @override
  Future<void> delete() async {}

  // open() already reads from the server.
  @override
  Future<TimetableDb?> openRemote() async => null;
}

JSObject get _wemlinDb => globalContext.getProperty<JSObject>('wemlinDb'.toJS);

class _HttpvfsSource implements SqlSource {
  @override
  Future<List<Map<String, Object?>>> query(String sql, [List<Object?> args = const []]) async {
    final params = <JSAny?>[for (final a in args) a.jsify()].toJS;
    final rows = await _wemlinDb.callMethod<JSPromise<JSArray<JSObject>>>('query'.toJS, sql.toJS, params).toDart;
    return [
      for (final row in rows.toDart)
        {
          for (final key in _keys(row))
            key: switch (row.getProperty<JSAny?>(key.toJS)) {
              null => null,
              final JSAny v when v.isA<JSUint8Array>() => Uint8List.fromList((v as JSUint8Array).toDart),
              final JSAny v when v.isA<JSNumber>() => _number(v as JSNumber),
              final JSAny v => v.dartify(),
            },
        },
    ];
  }

  // SQLite integers arrive as JS numbers; keep them ints so casts like `as int` hold.
  static num _number(JSNumber n) {
    final d = n.toDartDouble;
    return d == d.truncateToDouble() && d.abs() < 9007199254740992 ? d.toInt() : d;
  }

  static Iterable<String> _keys(JSObject o) =>
      (globalContext.getProperty<JSObject>('Object'.toJS).callMethod<JSArray<JSString>>('keys'.toJS, o)).toDart.map(
        (k) => k.toDart,
      );

  @override
  Future<void> close() async {}
}
