import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/pack_manager.dart';
import 'data/repository.dart';
import 'data/settings_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (app, packs) = await buildApp();
  // Look for a newer timetable in the background; never blocks startup.
  packs.checkForUpdate();
  runApp(app);
}

/// The app with its data sources, as started on a device. Also used by the
/// integration test.
Future<(Widget, PackManager)> buildApp() async {
  final settings = await SettingsStore.load();
  final packs = PackManager();
  await packs.load();
  final app = AppScope(
    repository: DefaultRepository(packs, settings),
    settings: settings,
    packs: packs,
    child: const WemlinApp(),
  );
  return (app, packs);
}
