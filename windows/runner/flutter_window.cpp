#include "flutter_window.h"

#include <optional>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <shellapi.h>

#include "flutter/generated_plugin_registrant.h"
#include "resource.h"

namespace {

constexpr UINT kTrayMessage = WM_APP + 1;
constexpr UINT kTrayId = 1;
constexpr UINT_PTR kOpenCommand = 1;
constexpr UINT_PTR kQuitCommand = 2;

NOTIFYICONDATAW TrayIconData(HWND window) {
  NOTIFYICONDATAW data{};
  data.cbSize = sizeof(data);
  data.hWnd = window;
  data.uID = kTrayId;
  return data;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  flutter::MethodChannel<> fullscreen(
      flutter_controller_->engine()->messenger(), "animediabrah/player",
      &flutter::StandardMethodCodec::GetInstance());
  fullscreen.SetMethodCallHandler([this](const auto& call, auto result) {
    if (call.method_name() != "setFullscreen" || !call.arguments() ||
        !std::holds_alternative<bool>(*call.arguments())) {
      result->NotImplemented();
      return;
    }
    SetPlayerFullscreen(std::get<bool>(*call.arguments()));
    result->Success();
  });
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  taskbar_created_ = RegisterWindowMessageW(L"TaskbarCreated");
  AddTrayIcon(GetHandle());
  return true;
}

void FlutterWindow::SetPlayerFullscreen(bool enabled) {
  if (enabled == (window_style_ != 0)) return;
  const auto window = GetHandle();
  if (enabled) {
    MONITORINFO info{};
    info.cbSize = sizeof(info);
    placement_.length = sizeof(placement_);
    if (!GetWindowPlacement(window, &placement_) ||
        !GetMonitorInfoW(MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST),
                         &info)) return;
    window_style_ = GetWindowLongPtrW(window, GWL_STYLE);
    SetWindowLongPtrW(window, GWL_STYLE, window_style_ & ~WS_OVERLAPPEDWINDOW);
    const auto& rect = info.rcMonitor;
    SetWindowPos(window, HWND_TOP, rect.left, rect.top, rect.right - rect.left,
                 rect.bottom - rect.top, SWP_FRAMECHANGED | SWP_NOOWNERZORDER);
  } else {
    SetWindowLongPtrW(window, GWL_STYLE, window_style_);
    window_style_ = 0;
    SetWindowPlacement(window, &placement_);
    SetWindowPos(window, nullptr, 0, 0, 0, 0,
                 SWP_FRAMECHANGED | SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER);
  }
}

void FlutterWindow::OnDestroy() {
  if (tray_window_) {
    auto data = TrayIconData(tray_window_);
    Shell_NotifyIconW(NIM_DELETE, &data);
    tray_window_ = nullptr;
  }
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

bool FlutterWindow::AddTrayIcon(HWND window) {
  auto data = TrayIconData(window);
  data.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP;
  data.uCallbackMessage = kTrayMessage;
  data.hIcon = LoadIconW(GetModuleHandleW(nullptr),
                        MAKEINTRESOURCEW(IDI_APP_ICON));
  wcscpy_s(data.szTip, L"AnimediaBrah");
  if (data.hIcon && Shell_NotifyIconW(NIM_ADD, &data)) {
    tray_window_ = window;
    return true;
  }
  return false;
}

void FlutterWindow::RestoreFromTray(HWND window) {
  ShowWindow(window, SW_RESTORE);
  SetForegroundWindow(window);
}

void FlutterWindow::ShowTrayMenu(HWND window) {
  HMENU menu = CreatePopupMenu();
  if (!menu) {
    return;
  }
  AppendMenuW(menu, MF_STRING, kOpenCommand, L"Open AnimediaBrah");
  AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
  AppendMenuW(menu, MF_STRING, kQuitCommand, L"Quit");
  SetMenuDefaultItem(menu, static_cast<UINT>(kOpenCommand), FALSE);
  POINT cursor{};
  GetCursorPos(&cursor);
  SetForegroundWindow(window);
  const UINT command = static_cast<UINT>(
      TrackPopupMenu(menu, TPM_RIGHTBUTTON | TPM_RETURNCMD | TPM_NONOTIFY,
                     cursor.x, cursor.y, 0, window, nullptr));
  DestroyMenu(menu);
  PostMessageW(window, WM_NULL, 0, 0);
  if (command == kOpenCommand) {
    RestoreFromTray(window);
  } else if (command == kQuitCommand) {
    DestroyWindow(window);
  }
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (taskbar_created_ != 0 && message == taskbar_created_) {
    tray_window_ = nullptr;
    if (!AddTrayIcon(hwnd) && !IsWindowVisible(hwnd)) {
      RestoreFromTray(hwnd);
    }
    return 0;
  }

  switch (message) {
    case WM_CLOSE:
      if (tray_window_) {
        ShowWindow(hwnd, SW_HIDE);
        return 0;
      }
      break;
    case kTrayMessage:
      if (lparam == WM_LBUTTONUP) {
        RestoreFromTray(hwnd);
      } else if (lparam == WM_RBUTTONUP || lparam == WM_CONTEXTMENU) {
        ShowTrayMenu(hwnd);
      }
      return 0;
    case WM_GETMINMAXINFO: {
      auto* limits = reinterpret_cast<MINMAXINFO*>(lparam);
      const auto window_dpi = GetDpiForWindow(hwnd);
      const auto dpi = window_dpi == 0 ? 96 : static_cast<int>(window_dpi);
      limits->ptMinTrackSize.x = MulDiv(360, dpi, 96);
      limits->ptMinTrackSize.y = MulDiv(500, dpi, 96);
      return 0;
    }
  }

  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      if (flutter_controller_) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
