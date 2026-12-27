import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

/// Light or dark on Linux, as the runner finds it (linux/runner/system_theme.cc). Flutter itself only
/// knows the desktop portal's setting and GTK themes whose name ends in "-dark", and so stays light on
/// many dark desktops. Every other system is left to Flutter ([ThemeMode.system]).
class SystemTheme {
  static const _channel = MethodChannel('takto/system_theme');

  static final mode = ValueNotifier(ThemeMode.system);

  /// Before the first frame, so that a dark desktop never sees a light window.
  static Future<void> load() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.linux) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') _set(call.arguments);
    });
    try {
      _set(await _channel.invokeMethod<bool>('isDark'));
    } on MissingPluginException {
      // Tests run without the runner.
    }
  }

  static void _set(Object? dark) {
    if (dark is bool) mode.value = dark ? ThemeMode.dark : ThemeMode.light;
  }
}
