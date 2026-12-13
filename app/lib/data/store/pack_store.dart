/// Where the timetable is kept: a downloaded file on phones, the web server
/// for the web version.
library;

import '../timetable_db.dart';

export 'pack_store_io.dart' if (dart.library.js_interop) 'pack_store_web.dart' show createPackStore;

abstract class PackStore {
  /// Phones download the timetable; the web version reads it from the server.
  bool get canDownload => true;

  /// Opens the installed timetable, or returns null when none is installed.
  Future<TimetableDb?> open();

  /// Takes the downloaded, gzip-compressed pack. Nothing is replaced yet.
  Future<void> stage(Stream<List<int>> gzipped);

  /// Replaces the installed timetable with the staged one and opens it.
  /// The caller closes the current database first.
  Future<TimetableDb> commit();

  /// Drops a staged download after a failure.
  Future<void> discard();

  /// Removes the installed timetable.
  Future<void> delete();

  /// Phones: the timetable read from the server as needed, for use while
  /// none is downloaded. Null when unavailable.
  Future<TimetableDb?> openRemote() async => null;
}
