/// Small in-memory cache with expiry and request de-duplication.
library;

class TtlCache<K, V> {
  TtlCache({required this.ttl, this.maxEntries = 100, DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final Duration ttl;
  final int maxEntries;
  final DateTime Function() _clock;
  final _entries = <K, (DateTime, V)>{}; // insertion-ordered: oldest first
  final _inFlight = <K, Future<V>>{};

  /// Cached value if still fresh; otherwise runs [load] once, even when
  /// several callers ask for the same key at the same time. Failures are not cached.
  Future<V> get(K key, Future<V> Function() load) {
    final hit = _entries[key];
    if (hit != null && _clock().difference(hit.$1) < ttl) return Future.value(hit.$2);
    final pending = _inFlight[key];
    if (pending != null) return pending;
    final f = load()
        .then((v) {
          _entries.remove(key);
          _entries[key] = (_clock(), v);
          while (_entries.length > maxEntries) {
            _entries.remove(_entries.keys.first);
          }
          return v;
        })
        .whenComplete(() {
          // Block body: returning the removed future would make it wait on itself.
          _inFlight.remove(key);
        });
    _inFlight[key] = f;
    return f;
  }

  void invalidate(K key) => _entries.remove(key);

  void clear() => _entries.clear();
}
