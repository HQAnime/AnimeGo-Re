import 'dart:async';

import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/Global.dart';
import 'package:animego/core/InputIntents.dart';
import 'package:animego/core/model/WatchEntry.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// Plays a direct video url with media_kit.
///
/// Sources that hand back an embed page keep using the WebView; this is for
/// the links that are already the video file, where there is nothing to sniff
/// out of a web page. [headers] go through to the request so streams that
/// check referer still play.
///
/// Controls come from AnimeOne's player: long hold for 2x, space toggles
/// play/pause, arrows skip, escape closes, double tap seeks left/right, and
/// the fast forward button jumps 80 seconds.
class NativePlayer extends StatefulWidget {
  const NativePlayer({
    Key? key,
    required this.url,
    this.headers,
    this.episodeLink,
    this.episodeName,
    this.animeLink,
    this.animeName,
    this.prevEpisodeLink,
    this.nextEpisodeLink,
  }) : super(key: key);

  final String url;
  final Map<String, String>? headers;

  /// Identity of the episode in watch history. Without it nothing is saved.
  final String? episodeLink;
  final String? episodeName;
  final String? animeLink;
  final String? animeName;

  /// Episodes either side of this one. Null at the ends of a show, where the
  /// buttons hide rather than doing nothing when pressed.
  final String? prevEpisodeLink;
  final String? nextEpisodeLink;

  @override
  State<NativePlayer> createState() => _NativePlayerState();
}

class _NativePlayerState extends State<NativePlayer> {
  late final Player _player = Player();
  late final VideoController _controller = VideoController(_player);

  bool _playing = false;
  bool _speedBoost = false;
  bool _disposed = false;
  int _positionSec = 0;
  int _durationSec = 0;

  Timer? _hideTimer;
  bool _overlayVisible = true;

  final _focusNode = FocusNode();
  final _subscriptions = <StreamSubscription<dynamic>>[];

  final global = Global();

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: []);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    _subscriptions.add(_player.stream.playing.listen((v) {
      if (mounted && v != _playing) setState(() => _playing = v);
    }));
    _subscriptions.add(_player.stream.position.listen((d) {
      final sec = d.inSeconds;
      if (mounted && sec != _positionSec) setState(() => _positionSec = sec);
    }));
    _subscriptions.add(_player.stream.duration.listen((d) {
      final sec = d.inSeconds;
      if (mounted && sec != _durationSec) setState(() => _durationSec = sec);
    }));

    // Walking on by itself is the point of having neighbours at all: nobody
    // should have to reach for a button when an episode finishes.
    _subscriptions.add(_player.stream.completed.listen((done) {
      if (done && mounted && !_disposed) _goTo(widget.nextEpisodeLink);
    }));

    _open();
  }

  /// Opens [url], or the current episode's url on first load.
  ///
  /// Called again when moving to another episode, which is why it resets the
  /// position and duration: leftover values from the previous episode would
  /// otherwise show on the new one until the stream reports over them.
  Future<void> _open([String? url]) async {
    final target = url ?? widget.url;
    if (target.isEmpty || _disposed) return;

    setState(() {
      _positionSec = 0;
      _durationSec = 0;
    });

    await _player.open(Media(target, httpHeaders: widget.headers));

    // Duration stays zero until the stream reports it, so waiting for that is
    // what makes a resume position land somewhere real instead of on zero.
    // Bounded because a stream that never reports one would spin forever.
    for (var waited = 0;
        waited < 40 && _durationSec <= 0 && mounted && !_disposed;
        waited++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (_disposed) return;

    final saved = global.watchEntryFor(widget.episodeLink);
    if (saved != null && saved.positionSec > 0) {
      _player.seek(Duration(seconds: saved.positionSec));
    }
    _player.play();
  }

  /// Moves to a neighbouring episode without leaving the player.
  ///
  /// Progress is saved first, since [_save] reads the position of whatever is
  /// currently playing and switching would drop it.
  Future<void> _goTo(String? url) async {
    if (url == null || url.isEmpty || _disposed) return;
    _save();
    await _open(url);
  }

  /// Records progress so the episode can be resumed. Re-saving the same
  /// episode replaces its entry rather than adding a second row.
  ///
  /// The title falls back to what is already saved, because [EpisodePage]
  /// writes an entry first and this would otherwise overwrite a good title
  /// with whatever the source happened to pass in.
  void _save() {
    final link = widget.episodeLink;
    if (link == null) return;

    // Past eight of every nine seconds, or twenty minutes in, counts as done.
    // Anything shorter would mark an episode finished on a mis-seek.
    final done = _durationSec > 0 &&
        (_positionSec >= _durationSec * 0.88 || _positionSec >= 20 * 60);

    final existing = global.watchEntryFor(link);
    global.saveWatchEntry(WatchEntry(
      episodeLink: link,
      episodeName: widget.episodeName ?? existing?.episodeName ?? widget.url,
      animeLink: widget.animeLink ?? existing?.animeLink,
      animeName: widget.animeName ?? existing?.animeName,
      positionSec: _positionSec,
      durationSec: _durationSec,
      // Never un-done an episode that was already marked finished.
      done: done || (existing?.done ?? false),
    ));
  }

  @override
  void dispose() {
    _disposed = true;
    // Saved before the player goes away, since that is what drops the position.
    _save();
    _hideTimer?.cancel();
    for (final sub in _subscriptions) {
      sub.cancel();
    }
    _subscriptions.clear();
    _focusNode.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual,
        overlays: SystemUiOverlay.values);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
    // Saving history notifies listeners that rebuild other pages, and dispose
    // can run while the route tree is locked. Let the frame finish first, then
    // save and teardown outside the locked tree.
    Future<void>.delayed(Duration.zero, () {
      try {
        _save();
      } finally {
        _player.dispose();
      }
    });
  }

  void _togglePlay() {
    if (_playing) {
      _player.pause();
    } else {
      _player.play();
    }
  }

  void _skip(Duration offset) {
    final pos = _player.state.position + offset;
    final clamped = pos >= Duration.zero ? pos : Duration.zero;
    final max = _player.state.duration;
    _player.seek(clamped > max ? max : clamped);
  }

  void _jump80() => _skip(const Duration(seconds: 80));

  void _onLongPressStart(LongPressStartDetails _) {
    _player.setRate(2.0);
    if (mounted) setState(() => _speedBoost = true);
  }

  void _onLongPressEnd(LongPressEndDetails _) {
    _player.setRate(1.0);
    if (mounted) setState(() => _speedBoost = false);
  }

  /// Tapping the video shows or hides the controls, which fade back out.
  void _onVideoTap() {
    _hideTimer?.cancel();
    setState(() => _overlayVisible = !_overlayVisible);
    if (_overlayVisible) {
      _hideTimer = Timer(const Duration(seconds: 10), () {
        if (mounted) setState(() => _overlayVisible = false);
      });
    }
  }

  void _close() {
    _save();
    // Popping straight from a tap during build would touch the navigator at a
    // bad moment, so it waits for this frame to finish.
    final nav = Navigator.of(context);
    Future.microtask(() => nav.pop());
  }

  String _format(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: {
        const SingleActivator(LogicalKeyboardKey.space): _TogglePlayIntent(),
        const SingleActivator(LogicalKeyboardKey.gameButtonA):
            _TogglePlayIntent(),
        const SingleActivator(LogicalKeyboardKey.gameButtonB): _CloseIntent(),
        const SingleActivator(LogicalKeyboardKey.arrowLeft):
            _SkipIntent(const Duration(seconds: -10)),
        const SingleActivator(LogicalKeyboardKey.arrowRight):
            _SkipIntent(const Duration(seconds: 30)),
        const SingleActivator(LogicalKeyboardKey.escape): _CloseIntent(),
        const SingleActivator(LogicalKeyboardKey.arrowUp):
            _SkipIntent(Duration.zero),
      },
      child: Actions(
        actions: {
          _TogglePlayIntent:
              CallbackAction(onInvoke: (_) => _togglePlay()),
          _SkipIntent:
              CallbackAction<_SkipIntent>(onInvoke: (i) => _skip(i.offset)),
          _CloseIntent: CallbackAction(onInvoke: (_) {
            _close();
            return null;
          }),
          ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) {
            _togglePlay();
            return null;
          }),
          BackIntent: CallbackAction<BackIntent>(onInvoke: (_) {
            _close();
            return null;
          }),
          NavigateIntent: CallbackAction<NavigateIntent>(onInvoke: (intent) {
            switch (intent.direction) {
              case TraversalDirection.left:
                _skip(const Duration(seconds: -10));
              case TraversalDirection.right:
                _skip(const Duration(seconds: 30));
              case TraversalDirection.up:
              case TraversalDirection.down:
                break;
            }
            return null;
          }),
        },
        child: Focus(
          focusNode: _focusNode,
          autofocus: true,
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.mediaPlay):
                  _togglePlay,
              const SingleActivator(LogicalKeyboardKey.mediaPause):
                  _togglePlay,
              const SingleActivator(LogicalKeyboardKey.mediaStop):
                  _togglePlay,
              const SingleActivator(LogicalKeyboardKey.mediaTrackPrevious):
                  () => _skip(const Duration(seconds: -10)),
              const SingleActivator(LogicalKeyboardKey.mediaTrackNext):
                  () => _skip(const Duration(seconds: 30)),
            },
            child: Scaffold(
              backgroundColor: Colors.black,
              body: Stack(
                children: [
                  Positioned.fill(
                    child: Video(controller: _controller, controls: null),
                  ),
                  // Transparent layer split left/right so double tap seeks
                  // backwards on the left and forwards on the right. Long
                  // press anywhere boosts to 2x until released.
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: _onVideoTap,
                          onDoubleTap: () =>
                              _skip(const Duration(seconds: -10)),
                          onLongPressStart: _onLongPressStart,
                          onLongPressEnd: _onLongPressEnd,
                          onLongPressCancel: () {
                            _player.setRate(1.0);
                            if (mounted) {
                              setState(() => _speedBoost = false);
                            }
                          },
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: _onVideoTap,
                          onDoubleTap: () =>
                              _skip(const Duration(seconds: 10)),
                          onLongPressStart: _onLongPressStart,
                          onLongPressEnd: _onLongPressEnd,
                          onLongPressCancel: () {
                            _player.setRate(1.0);
                            if (mounted) {
                              setState(() => _speedBoost = false);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    top: 8,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      ignoring: !_overlayVisible,
                      child: AnimatedOpacity(
                        opacity: _overlayVisible ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 300),
                        child: _buildTopBar(),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    left: 0,
                    right: 0,
                    child: AnimatedOpacity(
                      opacity: _speedBoost && !_overlayVisible ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 300),
                      child: _buildSpeedBadge(),
                    ),
                  ),
                  _buildControlsBar(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildControlsBar() {
    return Positioned(
      bottom: 8,
      left: 8,
      right: 8,
      child: IgnorePointer(
        ignoring: !_overlayVisible,
        child: AnimatedOpacity(
          opacity: _overlayVisible ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 300),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: const BoxDecoration(
              color: Color(0x44000000),
              borderRadius: BorderRadius.all(Radius.circular(100)),
            ),
            clipBehavior: Clip.antiAlias,
            child: Row(
              children: [
                IconButton(
                  icon: Icon(
                    _playing ? Icons.pause : Icons.play_arrow,
                    color: Colors.white,
                    size: 28,
                  ),
                  onPressed: _togglePlay,
                  tooltip: _playing
                      ? AppLocalizations.of(context).pause
                      : AppLocalizations.of(context).play,
                ),
                Expanded(
                  child: SliderTheme(
                    data: SliderThemeData(
                      trackHeight: 3,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 6),
                      overlayShape:
                          const RoundSliderOverlayShape(overlayRadius: 12),
                      activeTrackColor: Theme.of(context).colorScheme.primary,
                      inactiveTrackColor: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.16),
                      thumbColor: Theme.of(context).colorScheme.primary,
                      overlayColor: Theme.of(context)
                          .colorScheme
                          .primary
                          .withValues(alpha: 0.16),
                    ),
                    child: Slider(
                      value: _durationSec > 0
                          ? (_positionSec / _durationSec).clamp(0.0, 1.0)
                          : 0.0,
                      onChanged: (v) {
                        _player.seek(
                            Duration(seconds: (v * _durationSec).round()));
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSpeedBadge() {
    return const Center(
      child: Material(
        color: Color(0x44000000),
        shape: StadiumBorder(),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(
            '2x',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return SafeArea(
      bottom: false,
      child: Row(
        children: [
          const SizedBox(width: 8),
          Material(
            color: const Color(0x44000000),
            shape: const CircleBorder(),
            child: IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 24),
              onPressed: _close,
              tooltip: AppLocalizations.of(context).close,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0x44000000),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${_format(_positionSec)} / ${_format(_durationSec)}',
              style: const TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
          if (_speedBoost)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0x44000000),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  '2x',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          const Spacer(),
          Material(
            color: const Color(0x44000000),
            shape: const CircleBorder(),
            child: IconButton(
              icon: const Icon(Icons.fast_forward, color: Colors.white, size: 24),
              onPressed: _jump80,
              tooltip: AppLocalizations.of(context).skip80,
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}

class _TogglePlayIntent extends Intent {}

class _SkipIntent extends Intent {
  final Duration offset;
  const _SkipIntent(this.offset);
}

class _CloseIntent extends Intent {}
