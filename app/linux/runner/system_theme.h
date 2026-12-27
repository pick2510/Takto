#ifndef RUNNER_SYSTEM_THEME_H_
#define RUNNER_SYSTEM_THEME_H_

#include <flutter_linux/flutter_linux.h>

// Finds out whether the desktop is dark, gives GTK (the title bar) the same look, and tells the app
// over the channel "takto/system_theme", now and whenever it changes. Call it once.
void system_theme_start(FlBinaryMessenger* messenger);

#endif  // RUNNER_SYSTEM_THEME_H_
