#include "webview_player.h"

#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <windows.h>

#include <chrono>
#include <future>
#include <memory>
#include <string>
#include <thread>
#include <utility>

#include "webview/webview.h"

namespace {

using flutter::EncodableMap;
using flutter::EncodableValue;
using flutter::MethodCall;
using flutter::MethodChannel;
using flutter::MethodResult;
using flutter::StandardMethodCodec;

constexpr char kChannelName[] = "com.yihengquan.gogoanime";

// Checks the Edge WebView2 Runtime registry entries. Without this the webview
// library can block for a long time trying to create an environment when the
// runtime is missing.
bool HasWebView2Runtime() {
  static constexpr wchar_t kClientId[] =
      L"{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}";
  static constexpr wchar_t kClientState[] =
      L"SOFTWARE\\Microsoft\\EdgeUpdate\\ClientState\\";
#if defined(_M_X64) || defined(__x86_64__)
  static constexpr wchar_t kArch[] = L"x64";
#elif defined(_M_ARM64) || defined(__aarch64__)
  static constexpr wchar_t kArch[] = L"arm64";
#else
  static constexpr wchar_t kArch[] = L"x86";
#endif
  const HKEY hives[] = {HKEY_LOCAL_MACHINE, HKEY_CURRENT_USER};
  for (const HKEY hive : hives) {
    std::wstring path = std::wstring(kClientState) + kClientId;
    HKEY key = nullptr;
    if (RegOpenKeyExW(hive, path.c_str(), 0, KEY_READ | KEY_WOW64_32KEY,
                      &key) != ERROR_SUCCESS) {
      continue;
    }
    wchar_t dir[1024] = {};
    DWORD size = sizeof(dir);
    DWORD type = 0;
    const auto result = RegQueryValueExW(
        key, L"EBWebView", nullptr, &type, reinterpret_cast<LPBYTE>(dir),
        &size);
    RegCloseKey(key);
    if (result != ERROR_SUCCESS || dir[0] == L'\0') {
      continue;
    }
    std::wstring dll = dir;
    if (dll.back() != L'\\' && dll.back() != L'/') {
      dll += L'\\';
    }
    dll += L"EBWebView\\";
    dll += kArch;
    dll += L"\\EmbeddedBrowserWebView.dll";
    if (GetFileAttributesW(dll.c_str()) != INVALID_FILE_ATTRIBUTES) {
      return true;
    }
  }
  return false;
}

std::string StringArg(const EncodableMap& args, const char* key) {
  const auto it = args.find(EncodableValue(key));
  if (it == args.end()) return {};
  const auto* value = std::get_if<std::string>(&it->second);
  return value == nullptr ? std::string() : *value;
}

struct PlayerOptions {
  std::string url;
  std::string title;
  std::string script;
};

void RunPlayer(PlayerOptions options, std::shared_ptr<std::promise<bool>> ready) {
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  webview_t w = webview_create(0, nullptr);
  if (w == nullptr) {
    ready->set_value(false);
    ::CoUninitialize();
    return;
  }

  RECT work = {};
  SystemParametersInfoW(SPI_GETWORKAREA, 0, &work, 0);
  const int screen_w = work.right - work.left;
  const int screen_h = work.bottom - work.top;

  int width = screen_w * 9 / 10;
  if (width > 1280) width = 1280;
  if (width < 640) width = 640;
  int height = width * 9 / 16;
  if (height > screen_h * 9 / 10) {
    height = screen_h * 9 / 10;
    width = height * 16 / 9;
  }

  webview_set_title(w, options.title.c_str());
  webview_set_size(w, width, height, WEBVIEW_HINT_NONE);

  HWND hwnd = static_cast<HWND>(webview_get_window(w));
  if (hwnd != nullptr) {
    const int x = work.left + (screen_w - width) / 2;
    const int y = work.top + (screen_h - height) / 2;
    SetWindowPos(hwnd, nullptr, x, y, 0, 0,
                 SWP_NOZORDER | SWP_NOSIZE | SWP_NOACTIVATE);
    ShowWindow(hwnd, SW_SHOW);
    SetForegroundWindow(hwnd);
  }

  if (!options.script.empty()) {
    webview_init(w, options.script.c_str());
  }
  webview_navigate(w, options.url.c_str());
  ready->set_value(true);

  webview_run(w);
  webview_destroy(w);
  ::CoUninitialize();
}

}  // namespace

namespace animego {

void WebViewPlayer::Register(flutter::FlutterEngine* engine) {
  auto channel = std::make_unique<MethodChannel<EncodableValue>>(
      engine->messenger(), kChannelName, &StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler(
      [](const MethodCall<EncodableValue>& call,
         std::unique_ptr<MethodResult<EncodableValue>> result) {
        if (call.method_name() != "openWebPlayer") {
          result->NotImplemented();
          return;
        }

        PlayerOptions options;
        const auto* args = std::get_if<EncodableMap>(call.arguments());
        if (args != nullptr) {
          options.url = StringArg(*args, "url");
          options.title = StringArg(*args, "title");
          options.script = StringArg(*args, "script");
        }
        if (options.url.empty()) {
          result->Success(EncodableValue("failed"));
          return;
        }
        if (options.title.empty()) {
          options.title = "AnimeGo Player";
        }
        if (!HasWebView2Runtime()) {
          result->Success(EncodableValue("missing"));
          return;
        }

        auto ready = std::make_shared<std::promise<bool>>();
        auto future = ready->get_future();
        std::thread([options = std::move(options), ready]() mutable {
          RunPlayer(std::move(options), std::move(ready));
        }).detach();

        if (future.wait_for(std::chrono::seconds(5)) ==
                std::future_status::ready &&
            future.get()) {
          result->Success(EncodableValue("ok"));
        } else {
          result->Success(EncodableValue("failed"));
        }
      });

  static std::unique_ptr<MethodChannel<EncodableValue>> channel_storage =
      std::move(channel);
}

}  // namespace animego
