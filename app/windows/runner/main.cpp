#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <algorithm>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(80, 40);
  Win32Window::Size size(1040, 760);
  if (!window.Create(L"Takto", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  // On a small or enlarged screen the window would reach below the taskbar.
  MONITORINFO monitor = {sizeof(MONITORINFO)};
  RECT frame;
  if (::GetWindowRect(window.GetHandle(), &frame) &&
      ::GetMonitorInfo(::MonitorFromWindow(window.GetHandle(),
                                           MONITOR_DEFAULTTONEAREST),
                       &monitor)) {
    const RECT& work = monitor.rcWork;
    const LONG width =
        (std::min)(frame.right - frame.left, work.right - work.left);
    const LONG height =
        (std::min)(frame.bottom - frame.top, work.bottom - work.top);
    const LONG left = (std::min)(frame.left, work.right - width);
    const LONG top = (std::min)(frame.top, work.bottom - height);
    ::SetWindowPos(window.GetHandle(), nullptr, left, top, width, height,
                   SWP_NOZORDER | SWP_NOACTIVATE);
  }

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
