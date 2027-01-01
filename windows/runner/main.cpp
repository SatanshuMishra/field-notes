#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <flutter_windows.h>
#include <windows.h>

#include <knownfolders.h>
#include <ole2.h>
#include <shlobj.h>
#include <shobjidl.h>

#include <algorithm>
#include <string>
#include <utility>
#include <vector>

#include "flutter_window.h"
#include "system_channels.h"
#include "utils.h"
#include "window_geometry.h"

namespace {

struct OpeningFrame {
  Win32Window::Point origin;
  Win32Window::Size size;
};

RECT WorkAreaOf(HMONITOR monitor) {
  MONITORINFO info{};
  info.cbSize = sizeof(info);
  if (::GetMonitorInfo(monitor, &info)) {
    return info.rcWork;
  }
  RECT work{0, 0, 0, 0};
  if (::SystemParametersInfo(SPI_GETWORKAREA, 0, &work, 0)) {
    return work;
  }
  return RECT{0, 0, ::GetSystemMetrics(SM_CXSCREEN),
              ::GetSystemMetrics(SM_CYSCREEN)};
}

OpeningFrame OpeningFrameUnderCursor() {
  POINT cursor{0, 0};
  if (!::GetCursorPos(&cursor)) {
    cursor = POINT{0, 0};
  }
  HMONITOR monitor = ::MonitorFromPoint(cursor, MONITOR_DEFAULTTOPRIMARY);
  const RECT work = WorkAreaOf(monitor);
  const UINT dpi = FlutterDesktopGetDpiForMonitor(monitor);
  const SIZE opening =
      WindowSizeForContent(kOpeningWindowWidth, kOpeningWindowHeight, dpi);
  const SIZE minimum =
      WindowSizeForContent(kMinimumContentWidth, kMinimumContentHeight, dpi);
  const LONG work_width = work.right - work.left;
  const LONG work_height = work.bottom - work.top;
  const LONG width = std::max(std::min(opening.cx, work_width), minimum.cx);
  const LONG height = std::max(std::min(opening.cy, work_height), minimum.cy);
  const LONG left = work.left + (work_width - width) / 2;
  const LONG top = work.top + (work_height - height) / 2;
  return OpeningFrame{
      Win32Window::Point(static_cast<int>(left), static_cast<int>(top)),
      Win32Window::Size(static_cast<int>(width), static_cast<int>(height))};
}

#ifdef FIELD_NOTES_BENCH
constexpr int kBenchLongestSide = 100000;

std::wstring BenchEnvironment(const wchar_t* name) {
  wchar_t value[64]{};
  const DWORD length = ::GetEnvironmentVariableW(name, value, 64);
  if (length == 0 || length >= 64) {
    return std::wstring();
  }
  return std::wstring(value, length);
}

bool BenchSide(const std::wstring& text, int* side) {
  if (text.empty() || text.size() > 6) {
    return false;
  }
  int value = 0;
  for (const wchar_t digit : text) {
    if (digit < L'0' || digit > L'9') {
      return false;
    }
    value = value * 10 + (digit - L'0');
  }
  if (value < 1 || value > kBenchLongestSide) {
    return false;
  }
  *side = value;
  return true;
}

OpeningFrame BenchFrame(const OpeningFrame& opening) {
  const std::wstring size = BenchEnvironment(L"BENCH_SIZE");
  const size_t cross = size.find(L'x');
  int width = 0;
  int height = 0;
  if (cross == std::wstring::npos ||
      !BenchSide(size.substr(0, cross), &width) ||
      !BenchSide(size.substr(cross + 1), &height)) {
    return opening;
  }
  POINT cursor{0, 0};
  if (!::GetCursorPos(&cursor)) {
    cursor = POINT{0, 0};
  }
  HMONITOR monitor = ::MonitorFromPoint(cursor, MONITOR_DEFAULTTOPRIMARY);
  const RECT work = WorkAreaOf(monitor);
  const UINT dpi = FlutterDesktopGetDpiForMonitor(monitor);
  const SIZE frame = WindowSizeForContent(width, height, dpi);
  return OpeningFrame{
      Win32Window::Point(static_cast<int>(work.left), static_cast<int>(work.top)),
      Win32Window::Size(static_cast<int>(frame.cx),
                        static_cast<int>(frame.cy))};
}

void FloatBenchWindow(HWND window) {
  if (BenchEnvironment(L"BENCH_WINDOW") != L"float") {
    return;
  }
  const LONG_PTR style = ::GetWindowLongPtrW(window, GWL_EXSTYLE);
  ::SetWindowLongPtrW(window, GWL_EXSTYLE,
                      style | WS_EX_LAYERED | WS_EX_TRANSPARENT);
  ::SetLayeredWindowAttributes(window, 0, 255, LWA_ALPHA);
  ::SetWindowPos(window, HWND_TOPMOST, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
}
#endif

void StartInUserFolder() {
  PWSTR profile = nullptr;
  if (SUCCEEDED(::SHGetKnownFolderPath(FOLDERID_Profile, KF_FLAG_DEFAULT,
                                       nullptr, &profile)) &&
      !::SetCurrentDirectoryW(profile)) {
    OutputDebugStringW(L"Field Notes could not start in the user folder.\n");
  }
  ::CoTaskMemFree(profile);
}

int RunFieldNotes() {
  if (FAILED(::SetCurrentProcessExplicitAppUserModelID(kAppUserModelId))) {
    OutputDebugStringW(L"Field Notes could not set its app user model ID.\n");
  }

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments = GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
#ifdef FIELD_NOTES_BENCH
  const OpeningFrame frame = BenchFrame(OpeningFrameUnderCursor());
  if (!window.Create(L"Field Notes Bench", frame.origin, frame.size)) {
    return EXIT_FAILURE;
  }
  FloatBenchWindow(window.GetHandle());
#else
  const OpeningFrame frame = OpeningFrameUnderCursor();
  if (!window.Create(L"Field Notes", frame.origin, frame.size)) {
    return EXIT_FAILURE;
  }
#endif
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  return EXIT_SUCCESS;
}

}

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  if (::SetDllDirectoryW(L"")) {
    StartInUserFolder();
  } else {
    OutputDebugStringW(L"Field Notes could not narrow its DLL search.\n");
  }

  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  const bool ole_ready = SUCCEEDED(::OleInitialize(nullptr));

  const int exit_code = RunFieldNotes();

  if (ole_ready) {
    ::OleUninitialize();
  }
  return exit_code;
}
