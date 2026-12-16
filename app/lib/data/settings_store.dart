import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

/// Token compiled in with `--dart-define=OJP_TOKEN=...`; a token entered in
/// the settings screen takes precedence.
const _buildToken = String.fromEnvironment('OJP_TOKEN');

/// Address of Takto's OJP proxy (`proxy/` in the repository), compiled in with
/// `--dart-define=OJP_PROXY=https://...`. The proxy holds the key and shares its answers
/// between users, so the app ships without a key and one key's quota serves everyone.
const _buildProxy = String.fromEnvironment('OJP_PROXY');

/// Favorites, recently viewed stops and preferences, persisted locally.
class SettingsStore extends ChangeNotifier {
  SettingsStore(this._prefs) {
    _favorites = _readStops('favorites');
    _recents = _readStops('recents');
  }

  static Future<SettingsStore> load() async => SettingsStore(await SharedPreferences.getInstance());

  final SharedPreferences _prefs;
  late List<Stop> _favorites;
  late List<Stop> _recents;

  static const maxRecents = 15;

  List<Stop> get favorites => List.unmodifiable(_favorites);
  List<Stop> get recents => List.unmodifiable(_recents);

  /// How see-through the iOS glass is (tab bar, bar buttons).
  GlassLook get glassLook => GlassLook.values.asNameMap()[_prefs.getString('glassLook')] ?? GlassLook.clear;
  set glassLook(GlassLook v) {
    _prefs.setString('glassLook', v.name);
    notifyListeners();
  }

  bool get relativeTime => _prefs.getBool('relativeTime') ?? true;
  set relativeTime(bool v) {
    _prefs.setBool('relativeTime', v);
    notifyListeners();
  }

  /// The API key for live data. The web version has none: a browser cannot keep one secret, so
  /// it gets live data only through the proxy.
  String get ojpToken {
    if (kIsWeb) return '';
    final t = _prefs.getString('ojpToken') ?? '';
    return t.isNotEmpty ? t : _buildToken;
  }

  set ojpToken(String v) {
    _prefs.setString('ojpToken', v.trim());
    notifyListeners();
  }

  bool get hasOwnToken => (_prefs.getString('ojpToken') ?? '').isNotEmpty;

  @visibleForTesting
  String proxy = _buildProxy;

  /// Where train formations come from: the proxy (Takto's own server behind it), also when live
  /// data goes straight to OJP with the user's key, since OJP has none. Empty: no formations.
  String get formationProxy => proxy;

  /// Where live data comes from, or null for the timetable only. A key entered in the settings
  /// goes straight to OJP; otherwise the proxy, which needs no key; the built-in key last.
  ({String token, String? endpoint})? get liveSource {
    if (kIsWeb) return proxy.isNotEmpty ? (token: '', endpoint: proxy) : null;
    if (hasOwnToken) return (token: ojpToken, endpoint: null);
    if (proxy.isNotEmpty) return (token: '', endpoint: proxy);
    if (_buildToken.isNotEmpty) return (token: _buildToken, endpoint: null);
    return null;
  }

  /// Whether the timetable download was offered at the first start; asked once, whatever the answer.
  bool get packOffered => _prefs.getBool('packOffered') ?? false;
  set packOffered(bool v) {
    _prefs.setBool('packOffered', v);
    notifyListeners();
  }

  bool get onboarded => _prefs.getBool('onboarded') ?? false;
  set onboarded(bool v) {
    _prefs.setBool('onboarded', v);
    notifyListeners();
  }

  bool isFavorite(Stop s) => _favorites.contains(s);

  void toggleFavorite(Stop s) {
    _favorites.contains(s) ? _favorites.remove(s) : _favorites.add(s);
    _writeStops('favorites', _favorites);
  }

  /// [to] is the index after removing the item (as ReorderableListView.onReorderItem gives it).
  void reorderFavorite(int from, int to) {
    final s = _favorites.removeAt(from);
    _favorites.insert(to, s);
    _writeStops('favorites', _favorites);
  }

  void addRecent(Stop s) {
    _recents
      ..remove(s)
      ..insert(0, Stop(ref: s.ref, name: s.name, lat: s.lat, lon: s.lon));
    if (_recents.length > maxRecents) _recents.removeLast();
    _writeStops('recents', _recents);
  }

  void clearRecents() {
    _recents.clear();
    _writeStops('recents', _recents);
  }

  List<Stop> _readStops(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return [];
    try {
      return [for (final j in jsonDecode(raw) as List) Stop.fromJson(j as Map<String, dynamic>)];
    } catch (_) {
      return [];
    }
  }

  void _writeStops(String key, List<Stop> stops) {
    _prefs.setString(key, jsonEncode([for (final s in stops) s.toJson()]));
    notifyListeners();
  }
}

/// The iOS glass: [clear] Liquid Glass as the system draws it (still frosted
/// with the system's Increase Contrast), [tinted] more colour and less see-through
/// (like iOS 26's Tinted), [frosted] almost opaque (like Reduce Transparency).
enum GlassLook { clear, tinted, frosted }
