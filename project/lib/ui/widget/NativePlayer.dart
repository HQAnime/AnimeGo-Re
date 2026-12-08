import 'dart:async';

import 'package:animego/core/Global.dart';
import 'package:animego/core/model/WatchEntry.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

/// Plays a direct video url with media_kit.
///
/// Sources that hand back an embed page keep using the WebView; this is for
/// the links that are already the video file, where there is nothing to sniff
/// out of a web page. [headers] go through to the request so streams that
/// check referer still play.
class NativePlayer extends StatefulWidget {
  const NativePlayer({
    Key? key,
    required this.url,
    this.headers,
    this.episodeLink,
    this.episodeName,
    this.animeLink,
    this.animeName,
  }) : super(key: key);

  final String url;
  final Map<String, String>? headers;

  /// Identity of the episode in watch history. Without it nothing is saved.
  final String? episodeLink;
  final String? episodeName;
  final String? animeLink;
  final String? animeName;

  @override
  State<NativePlayer> createState() => _NativePlayerState();
}

class _NativePlayerState extends State<NativePlayer> {
  late final Player _player = Player();
  late final VideoController _controller = VideoController(_player);

  bool _playing = false;
  int _positionSec = 0;
  int _durationSec = 0;

  final global = Global();

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: []);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    _player.stream.playing.listen((v) {
      if (mounted) setState(() => _playing = v);
    });
    _player.stream.position.listen((d) {
      if (mounted) setState(() => _positionSec = d.inSeconds);
    });
    _player.stream.duration.listen((d) {
      if (mounted) setState(() => _durationSec = d.inSeconds);
    });

    _open();
  }

  Future<void> _open() async {
    await _player.open(Media(widget.url, httpHeaders: widget.headers));

    // Duration stays zero until the stream reports it, so waiting for that is
    // what makes a resume position land somewhere real instead of on zero.
    // Bounded because a stream that never reports one would spin forever.
    for (var waited = 0; waited < 40 && _durationSec <= 0 && mounted; waited++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }

    final saved = global.watchEntryFor(widget.episodeLink);
    if (saved != null && saved.positionSec > 0) {
      _player.seek(Duration(seconds: saved.positionSec));
    }
    _player.play();
  }

  /// Records progress so the episode can be resumed. Re-saving the same
  /// episode replaces its entry rather than adding a second row.
  void _save() {
    final link = widget.episodeLink;
    if (link == null) return;

    // Past eight of every nine seconds, or twenty minutes in, counts as done.
    // Anything shorter would mark an episode finished on a mis-seek.
    final done = _durationSec > 0 &&
        (_positionSec >= _durationSec * 0.88 || _positionSec >= 20 * 60);

    global.saveWatchEntry(WatchEntry(
      episodeLink: link,
      episodeName: widget.episodeName ?? widget.url,
      animeLink: widget.animeLink,
      animeName: widget.animeName,
      positionSec: _positionSec,
      durationSec: _durationSec,
      done: done,
    ));
  }

  @override
  void dispose() {
    // Saved before the player goes away, since that is what drops the position.
    _save();
    _player.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual,
        overlays: SystemUiOverlay.values);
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
    return Scaffold(
      backgroundColor: Colors.black,
      body: Video(controller: _controller, controls: null),
    );
  }
}
