import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Thin wrapper around the platform channel implemented natively.
///
/// The native side opens a real WebView, solves the Cloudflare challenge and
/// returns `[cookie, userAgent]`.
class NativeBridge {
  NativeBridge._();

  static const MethodChannel _channel =
      MethodChannel('com.yihengquan.gogoanime');

  /// The bypass is only implemented on Android for now.
  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  /// Windows has a tiny native WebView2 window that can play embed pages.
  static bool get supportsDesktopWebView => !kIsWeb && Platform.isWindows;

  /// Plays [url] in the native WebView window on Windows.
  ///
  /// Returns `ok`, `missing` when the WebView2 runtime is not installed, or
  /// `failed` when the window could not be opened.
  static Future<String> openWebPlayer({
    required String url,
    String? title,
    String? script,
  }) async {
    if (!supportsDesktopWebView || url.isEmpty) return 'failed';
    try {
      final result = await _channel.invokeMethod<String>(
        'openWebPlayer',
        <String, dynamic>{
          'url': url,
          if (title != null && title.isNotEmpty) 'title': title,
          if (script != null && script.isNotEmpty) 'script': script,
        },
      );
      return result ?? 'failed';
    } catch (e) {
      print('NativeBridge.openWebPlayer failed: $e');
      return 'failed';
    }
  }

  /// Runs the browser check for [link] and returns `[cookie, userAgent]`.
  ///
  /// Both entries are empty when the platform is unsupported or the user
  /// cancelled the challenge.
  static Future<List<String>> getCookie({
    required String link,
    bool dark = false,
  }) async {
    if (!isSupported) return const ['', ''];
    try {
      final result = await _channel.invokeMethod<List<dynamic>>(
        'getCookie',
        <String, dynamic>{'link': link, 'dark': dark},
      );
      if (result == null) return const ['', ''];
      return result.map((entry) => entry?.toString() ?? '').toList();
    } catch (e) {
      print('NativeBridge.getCookie failed: $e');
      return const ['', ''];
    }
  }
}
