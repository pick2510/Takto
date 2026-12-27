import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show GestureBinding;
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart' show LiquidGlassWidgets;
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'ui/desktop.dart';
import 'ui/system_theme.dart';
import 'ui/widgets.dart';
import 'data/pack_manager.dart';
import 'data/repository.dart';
import 'data/settings_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Safari on iPhone and iPad hands touches over at an uneven rhythm, not in step with the frames:
  // without resampling, a scrolled list moves by uneven steps and jitters.
  if (kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) GestureBinding.instance.resamplingEnabled = true;
  // Liquid Glass shaders, loaded before the first frame.
  await LiquidGlassWidgets.initialize();
  final (app, packs) = await buildApp();
  runApp(LiquidGlassWidgets.wrap(brightnessResolver: Theme.maybeBrightnessOf, child: app));
  // Look for a newer timetable in the background, at start and whenever the app
  // comes back; installed on Wi-Fi without asking. Never blocks startup. The web
  // version always reads the current one from the server.
  if (packs.canDownload) {
    void update() => packs.autoUpdate(onWifi: _onWifi);
    if (packs.db == null) {
      packs.checkForUpdate(); // only to offer the first download in Settings
    } else {
      update();
    }
    AppLifecycleListener(onResume: update);
  }
}

/// Wi-Fi or cable: a 30 MB timetable update costs no mobile data. A computer may not say what it is
/// connected with (Linux without NetworkManager); only a mobile connection holds it back.
Future<bool> _onWifi() async {
  try {
    final kinds = await Connectivity().checkConnectivity();
    if (isDesktop) return !kinds.contains(ConnectivityResult.mobile);
    return kinds.contains(ConnectivityResult.wifi) || kinds.contains(ConnectivityResult.ethernet);
  } catch (_) {
    return isDesktop;
  }
}

/// The app with its data sources, as started on a device. Also used by the
/// integration test.
Future<(Widget, PackManager)> buildApp() async {
  await SystemTheme.load();
  await LineColors.load(rootBundle);
  final settings = await SettingsStore.load();
  final packs = PackManager();
  await packs.load();
  final app = AppScope(
    repository: DefaultRepository(packs, settings),
    settings: settings,
    packs: packs,
    child: const TaktoApp(),
  );
  return (app, packs);
}
