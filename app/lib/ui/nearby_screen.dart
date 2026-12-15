import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../app.dart';
import '../data/timetable_db.dart' show distanceMetres;
import '../models.dart';
import 'departures_screen.dart';
import 'widgets.dart';
import 'adaptive.dart';
import 'glass.dart';
import '../l10n/l10n.dart';

/// Stops around the user, as a list or on a map. Widens the search from
/// 500 m to 3 km when nothing is close, like the original app.
class NearbyScreen extends StatefulWidget {
  const NearbyScreen({super.key, this.showMap = false});

  final bool showMap;

  @override
  State<NearbyScreen> createState() => _NearbyScreenState();
}

const _radii = [500.0, 3000.0];

class _NearbyScreenState extends State<NearbyScreen> {
  (double, double)? _position;
  List<Stop>? _stops;

  /// Lines departing from the stops listed (offline timetable), filled in after the stops are shown.
  Map<String, List<StopLine>> _lines = const {};
  String? _error;
  int _radius = 0;
  late bool _map = widget.showMap;
  bool _started = false;
  bool _visible = false;
  bool _locating = false;
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    // Back from another app, the user may have moved too.
    _lifecycle = AppLifecycleListener(onResume: () => _relocate());
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Called when the tab is shown or hidden (TickerMode changes): the user may have moved since.
    final visible = TickerMode.valuesOf(context).enabled;
    if (!_started) {
      _started = true;
      _locate();
    } else if (visible && !_visible) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _relocate());
    }
    _visible = visible;
  }

  /// Locates again while the list stays on screen; it is replaced when the new one is there.
  void _relocate() {
    if (!mounted || !TickerMode.valuesOf(context).enabled || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _locate(quiet: _stops != null);
  }

  Future<(double, double)> _gps() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw t.locationOff;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      throw t.locationDenied;
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
    );
    return (p.latitude, p.longitude);
  }

  Future<void> _locate({bool quiet = false}) async {
    if (_locating) return;
    _locating = true;
    if (quiet) {
      _radius = 0;
    } else {
      setState(() {
        _error = null;
        _stops = null;
        _radius = 0;
      });
    }
    try {
      final scope = AppScope.of(context);
      final pos = await (scope.locator ?? _gps)();
      _position = pos;
      await _find(scope);
    } catch (e) {
      // A quiet update that fails keeps the list it had.
      if (mounted && !quiet) setState(() => _error = '$e');
    } finally {
      _locating = false;
    }
  }

  Future<void> _find(AppScope scope) async {
    final (lat, lon) = _position!;
    var stops = await scope.repository.nearby(lat, lon, radius: _radii[_radius]);
    stops = [
      for (final s in stops)
        s.distance != null || s.lat == null ? s : s.withDistance(distanceMetres(lat, lon, s.lat!, s.lon!)),
    ]..sort((a, b) => (a.distance ?? 0).compareTo(b.distance ?? 0));
    if (stops.isEmpty && _radius < _radii.length - 1) {
      _radius++;
      return _find(scope);
    }
    if (!mounted) return;
    setState(() => _stops = stops);
    final lines = await scope.repository.linesAt(stops);
    if (mounted && lines.isNotEmpty) setState(() => _lines = lines);
  }

  void _open(Stop s) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DeparturesScreen(stop: s)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: extendBehindBar(context),
      appBar: AppBar(
        title: Text(t.tabNearby),
        actions: [
          BarButton(
            tooltip: _map ? t.list : t.map,
            icon: _map ? Icons.list : Icons.map_outlined,
            appleIcon: _map ? CupertinoIcons.list_bullet : CupertinoIcons.map,
            onPressed: () => setState(() => _map = !_map),
          ),
          BarButton(
            tooltip: t.locateMe,
            icon: Icons.my_location,
            appleIcon: CupertinoIcons.location_fill,
            onPressed: _locate,
          ),
          const BarEdge(),
        ],
      ),
      body: ScrollEdge(bottom: true, child: Builder(builder: (context) => _body(context))),
    );
  }

  Widget _body(BuildContext context) {
    if (_error != null) {
      return EmptyState(
        icon: Icons.location_disabled,
        text: _error!,
        action: FilledButton.tonal(onPressed: _locate, child: Text(t.tryAgain)),
      );
    }
    final stops = _stops;
    if (stops == null) return const Center(child: CircularProgressIndicator.adaptive());
    if (stops.isEmpty) {
      return EmptyState(
        icon: Icons.wrong_location_outlined,
        text:
            t.noStopsWithin(formatDistance(_radii.last)) +
            (AppScope.of(context).repository.hasOfflineData ? '' : '\n${t.noStopsHint}'),
      );
    }
    if (_map) return _NearbyMap(position: _position!, stops: stops, onOpen: _open);
    return ListView(
      children: [
        if (_radius > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(t.widerRadius(formatDistance(_radii.first), formatDistance(_radii[_radius]))),
          ),
        for (final s in stops)
          StopTile(
            stop: s,
            lines: _lines[s.ref] ?? const [],
            leading: Icon(pickIcon(context, Icons.place, CupertinoIcons.placemark_fill)),
            onTap: () => _open(s),
          ),
      ],
    );
  }
}

class _NearbyMap extends StatelessWidget {
  const _NearbyMap({required this.position, required this.stops, required this.onOpen});

  final (double, double) position;
  final List<Stop> stops;
  final void Function(Stop) onOpen;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final me = LatLng(position.$1, position.$2);
    return FlutterMap(
      options: MapOptions(initialCenter: me, initialZoom: 16, minZoom: 6, maxZoom: 19),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'io.strebel.takto',
        ),
        MarkerLayer(
          markers: [
            for (final s in stops.where((s) => s.lat != null))
              Marker(
                point: LatLng(s.lat!, s.lon!),
                width: 160,
                height: 56,
                alignment: Alignment.topCenter,
                child: GestureDetector(
                  onTap: () => onOpen(s),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: cs.surface,
                          borderRadius: BorderRadius.circular(6),
                          boxShadow: const [BoxShadow(blurRadius: 3, color: Colors.black26)],
                        ),
                        child: Text(
                          s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                      Icon(Icons.location_on, color: cs.primary, size: 30),
                    ],
                  ),
                ),
              ),
            Marker(
              point: me,
              width: 22,
              height: 22,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.blue,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black38)],
                ),
              ),
            ),
          ],
        ),
        SimpleAttributionLayer.singleLink(text: t.osmCredit),
      ],
    );
  }
}
