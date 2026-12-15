#ifndef RUNNER_WEBVIEW_PLAYER_H_
#define RUNNER_WEBVIEW_PLAYER_H_

#include <flutter/flutter_engine.h>

namespace animego {

// Opens embed pages in a small native WebView2 window on Windows.
class WebViewPlayer {
 public:
  // Registers the method channel on the given engine. Must be called from the
  // platform thread.
  static void Register(flutter::FlutterEngine* engine);
};

}  // namespace animego

#endif  // RUNNER_WEBVIEW_PLAYER_H_
