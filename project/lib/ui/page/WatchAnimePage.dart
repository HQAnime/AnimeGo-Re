import 'dart:convert';

import 'package:animego/core/Util.dart';
import 'package:animego/core/model/VideoServer.dart';
import 'package:animego/core/native/NativeBridge.dart';
import 'package:animego/core/web/WebViewScripts.dart';
import 'package:animego/ui/widget/NativePlayer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// WatchAnimePage class
class WatchAnimePage extends StatefulWidget {
  const WatchAnimePage({
    Key? key,
    required this.video,
  }) : super(key: key);

  final VideoServer video;

  @override
  _WatchAnimePageState createState() => _WatchAnimePageState();
}

class _WatchAnimePageState extends State<WatchAnimePage> {
  bool _isLoading = true;
  late final _controller = WebViewController();

  /// Whether this link is played natively instead of through a WebView.
  ///
  /// A direct video file has no embed page to load, so there is nothing for
  /// the WebView to do but wrap it in Chromium. iOS stays on the WebView: the
  /// media_kit ios lib is not wired up here.
  late final bool _useNative = !widget.video.isEmbed && !Util.isIOS();

  /// Embed pages on Windows use the native WebView2 window instead of
  /// webview_flutter, since that plugin has no Windows implementation.
  late final bool _useDesktopWebView =
      widget.video.isEmbed && NativeBridge.supportsDesktopWebView;

  bool _openingDesktop = false;
  bool _desktopOpened = false;
  String? _desktopError;

  void _setupWebViewController() {
    final isEmbed = widget.video.isEmbed;
    _controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) {
          final uri = Uri.tryParse(request.url);
          if (uri == null) return NavigationDecision.prevent;

          // Embed players (e.g. HiAnime) are full pages that must load, but
          // clicking an ad overlay would otherwise navigate the whole WebView
          // away. Only allow the player's own site and inline schemes.
          if (isEmbed) {
            if (_isAllowedEmbed(uri)) return NavigationDecision.navigate;
            return NavigationDecision.prevent;
          }

          // Non-embed players stay locked to the chosen server's link.
          final link = widget.video.link;
          if (link != null && request.url.contains(link)) {
            return NavigationDecision.navigate;
          }
          return NavigationDecision.prevent;
        },
        onPageFinished: (url) async {
          // inject our js script
          await _controller
              .runJavaScript(isEmbed ? WebViewScripts.adBlock : _JS_SCRIPT);
        },
      ))
      ..addJavaScriptChannel(
        "Flutter",
        onMessageReceived: (JavaScriptMessage message) {
          final data = jsonDecode(message.message);
          print("From webview: $data");
        },
      )
      ..loadRequest(Uri.parse(widget.video.link ?? ''));

    setState(() {
      _isLoading = false;
    });
  }

  /// Whether [uri] is the embed player itself or an inline/non-http scheme.
  ///
  /// Ads almost always live on an unrelated domain, so anything outside the
  /// player's registrable domain is treated as an ad and blocked.
  bool _isAllowedEmbed(Uri uri) {
    const inlineSchemes = {'about', 'data', 'blob', 'javascript'};
    if (inlineSchemes.contains(uri.scheme)) return true;

    final base = Uri.tryParse(widget.video.link ?? '');
    if (base == null || base.host.isEmpty) return true;

    return _registrableDomain(uri.host) == _registrableDomain(base.host);
  }

  /// The last two labels of a host (e.g. `a.b.example.com` -> `example.com`).
  String _registrableDomain(String host) {
    final parts = host.split('.');
    if (parts.length <= 2) return host;
    return parts.sublist(parts.length - 2).join('.');
  }

  @override
  void initState() {
    super.initState();

    // The native player sets its own orientation and system UI, so only the
    // WebView path needs it here.
    if (_useNative) return;
    if (_useDesktopWebView) {
      _openingDesktop = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _openDesktopPlayer());
      return;
    }
    // Desktop has no WebView implementation; the fallback screen handles it.
    if (!Util.supportsWebView()) return;

    // Fullscreen mode
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: []);
    // Landscape only
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    _setupWebViewController();
  }

  /// Opens the embed link in the native Windows WebView2 window, then leaves
  /// this route so playback is not hidden behind an extra Flutter page.
  Future<void> _openDesktopPlayer() async {
    if (!mounted) return;
    setState(() {
      _openingDesktop = true;
      _desktopOpened = false;
      _desktopError = null;
    });

    final result = await NativeBridge.openWebPlayer(
      url: widget.video.link ?? '',
      title: widget.video.episodeName ?? widget.video.title ?? 'AnimeGo Player',
      script: WebViewScripts.adBlock,
    );
    if (!mounted) return;

    if (result == 'ok') {
      setState(() {
        _openingDesktop = false;
        _desktopOpened = true;
      });
      final popped = await Navigator.of(context).maybePop();
      if (!mounted) return;
      if (!popped) setState(() => _desktopOpened = true);
      return;
    }

    setState(() {
      _openingDesktop = false;
      _desktopError = result;
    });
  }

  @override
  void dispose() {
    if (_useNative || _useDesktopWebView || !Util.supportsWebView()) {
      super.dispose();
      return;
    }

    // Reset UI overlay
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual,
        overlays: SystemUiOverlay.values);
    // Reset orientation
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_useNative) {
      return NativePlayer(
        url: widget.video.link ?? '',
        episodeLink: widget.video.episodeLink,
        episodeName: widget.video.episodeName,
        animeLink: widget.video.animeLink,
        animeName: widget.video.animeName,
        prevEpisodeLink: widget.video.prevEpisodeLink,
        nextEpisodeLink: widget.video.nextEpisodeLink,
      );
    }

    if (_useDesktopWebView) {
      return _buildDesktopWebView();
    }

    if (!Util.supportsWebView()) {
      return _buildNoWebView();
    }

    return Scaffold(
      appBar: Util.isIOS()
          ? AppBar(
              title: Text(widget.video.title ?? ''),
            )
          : null,
      body: _isLoading
          ? Container()
          : WebViewWidget(
              controller: _controller,
            ),
    );
  }

  Widget _buildDesktopWebView() {
    final link = widget.video.link;
    final title = widget.video.episodeName ?? widget.video.title ?? 'Playback';
    final message = _desktopError == 'missing'
        ? 'The built-in player needs Microsoft Edge WebView2 Runtime. '
            'Install it, or open this server in your browser.'
        : 'Could not open the built-in player window.';

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_openingDesktop) ...[
                const CircularProgressIndicator(),
                const SizedBox(height: 12),
                const Text('Opening player window...'),
              ] else ...[
                Icon(
                  _desktopOpened
                      ? Icons.play_circle_outline
                      : Icons.open_in_browser,
                  size: 48,
                ),
                const SizedBox(height: 12),
                Text(
                  _desktopOpened ? 'Playing in the player window' : message,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  icon: const Icon(Icons.refresh),
                  label: Text(_desktopOpened ? 'Open again' : 'Try again'),
                  onPressed: _openDesktopPlayer,
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Open in browser'),
                  onPressed: link == null || link.isEmpty
                      ? null
                      : () => launchUrlString(link),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Embed pages need a WebView. On desktop there is no implementation, so
  /// hand the link to the system browser instead of crashing.
  Widget _buildNoWebView() {
    final link = widget.video.link;
    return Scaffold(
      appBar: AppBar(title: Text(widget.video.title ?? 'Playback')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.open_in_browser, size: 48),
              const SizedBox(height: 12),
              const Text(
                'This server is an embed page and needs a WebView, which is '
                'not available on this platform. Open it in your browser '
                'instead.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                icon: const Icon(Icons.open_in_new),
                label: const Text('Open in browser'),
                onPressed: link == null || link.isEmpty
                    ? null
                    : () => launchUrlString(link),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _JS_SCRIPT = """
    // a wrapper to send messages to the flutter side
    function send_flutter(...args) {
        Flutter.postMessage(JSON.stringify(args));
    }

    // send an event message with event:: prefix
    function send_event(event, message) {
        send_flutter('event::' + event, message);
    }
  
    // macOS needs some additional work to fullscreen the video
    const is_mac = navigator.platform.toUpperCase().indexOf('MAC') >= 0;
    var has_seen_video = false;
    var has_setup = false;

    // remove iframes and check for video src
    setInterval(function() {
        const iframes = document.querySelectorAll('iframe');
        iframes.forEach(function(iframe) {
            iframe.remove();
            removed_iframe_count += 1;
            send_flutter('iframe removed');
        });
        
        if (!has_setup) {
            send_flutter('Setup');
            has_setup = true;
        }
        
        if (has_seen_video) {
            return;
        }

        send_flutter('tick');

        const videos = document.querySelectorAll('video');
        if (videos && videos.length > 0) {
            const the_video = videos[0];
            const video_src = the_video.src;
            if (video_src != "") {
                has_seen_video = true;
                send_flutter('Video', video_src);

                // this event is only required on macOS
                the_video.click();
                the_video.play();
            } else {
                send_flutter("trying to play video");
                // play and pause the video to get the src
                the_video.click()
                the_video.play();
                setTimeout(() => {
                    the_video.pause();
                }, 1000);
            }
        }
    }, is_mac ? 1000 : 300);

    const valid_video_extensions = [".m3u8", ".ts", ".jpg", ".svg", ".ico", ".css", ".tff", ".vtt", ".srt", ".html", ".woff", ".js"];
    const valid_url_string = ["/ep."];
    source_url = window.location.href;

    // block unnecessary requests
    XMLHttpRequest.prototype.orgOpen = XMLHttpRequest.prototype.open;
    XMLHttpRequest.prototype.open = function(method, url, async, user, password) {
        send_flutter(method, url, async, user, password);

        // we haven't find the video yet
        if (!has_seen_video) {
            // always allow before we find the video
            send_flutter("Allowed");
            this.orgOpen.apply(this, arguments);
            return;
        }

        // apply very strict rules once the video starts playing
        // check if the url is a video and allow it
        if (valid_video_extensions.some((ext) => url.endsWith(ext)) || valid_url_string.some((str) => url.includes(str))) {
            send_flutter('Streaming');
            has_seen_video = true;
            this.orgOpen.apply(this, arguments);
            return;
        };

        send_flutter("Blocked");
    };

    // block popups
    window.open = function() { send_flutter('Disabled popup') };

    // remove all href links to prevent going to another page
    document.addEventListener('DOMContentLoaded', function() {
        const links = document.querySelectorAll('[href]');
        links.forEach(function(link) {
            link.href = 'javascript:void(0)';
        });
    });

    // detect fullscreen
    document.addEventListener('fullscreenchange', function() {
        send_event('fullscreen');
    });

    // remove right click menu
    document.addEventListener('contextmenu', function(e) {
        e.preventDefault();
    });

    // styling changes
    document.body.style.backgroundColor = "black";
""";
