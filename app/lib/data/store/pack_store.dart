/// Where the offline timetable is kept: a file on phones, browser storage on
/// the web.
library;

import '../timetable_db.dart';

export 'pack_store_io.dart' if (dart.library.js_interop) 'pack_store_web.dart' show createPackStore;

abstract class PackStore {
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
}
