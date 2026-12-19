import 'package:android_intent_plus/android_intent.dart';
import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/Global.dart';
import 'package:animego/core/Util.dart';
import 'package:animego/core/model/BasicAnime.dart';
import 'package:animego/core/model/OneEpisodeInfo.dart';
import 'package:animego/core/model/VideoServer.dart';
import 'package:animego/core/model/WatchEntry.dart';
import 'package:animego/core/native/NativeBridge.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/WatchAnimePage.dart';
import 'package:animego/ui/widget/LoadingSwitcher.dart';
import 'package:animego/ui/widget/SearchAnimeButton.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// EpisodePage class
class EpisodePage extends StatefulWidget {
  const EpisodePage({
    Key? key,
    required this.info,
  }) : super(key: key);

  final BasicAnime? info;

  @override
  _EpisodePageState createState() => _EpisodePageState();
}

class _EpisodePageState extends State<EpisodePage> {
  OneEpisodeInfo? info;
  bool _failed = false;
  bool _autoOpened = false;
  final global = Global();
  String? fomattedName;

  @override
  void initState() {
    super.initState();
    this.loadEpisodeInfo(widget.info?.link, widget.info?.name);
  }

  /// [name] is the label the caller had, e.g. `03` from the episode list. It
  /// is passed through because sources use it for the app bar title; dropping
  /// it made giriGiri fall back to digits scraped out of the video filename.
  void loadEpisodeInfo(String? link, String? name) {
    if (mounted) {
      setState(() {
        info = null;
        _failed = false;
        _autoOpened = false;
      });
    }

    final parser = SourceManager().active;
    parser.episode(BasicAnime(name, link)).then((info) {
      if (!mounted) return;
      if (info == null) {
        setState(() => _failed = true);
        return;
      }
      setState(() {
        this.info = info;
        this.fomattedName =
            info.name?.split(RegExp(r"[^a-zA-Z0-9]")).join('+');
      });

      // A source with one server has nothing to choose. Play it straight
      // away and replace this page so Back returns to the anime detail.
      if (info.servers.length == 1) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _autoOpened) return;
          _autoOpened = true;
          playServer(info.servers.first, replace: true);
        });
      }
    }).catchError((_) {
      if (mounted) setState(() => _failed = true);
    });
  }

  String _formatSec(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          info == null
              ? l10n.loading
              : l10n.episodeNumber(info?.currentEpisode ?? '??'),
        ),
      ),
      body: LoadingSwitcher(
        loading: this.info == null && !_failed,
        child: this.renderBody(),
        repeat: true,
      ),
      bottomNavigationBar: AnimatedOpacity(
        duration: Duration(milliseconds: 300),
        opacity: this.info != null ? 1 : 0,
        child: BottomAppBar(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: this.info != null
                ? <Widget>[
                    Tooltip(
                      message: l10n.previousEpisode,
                      child: IconButton(
                        onPressed: this.info?.prevEpisodeLink != null
                            ? () {
                                this.loadEpisodeInfo(
                                  this.info?.prevEpisodeLink,
                                  fomattedName,
                                );
                              }
                            : null,
                        icon: Icon(Icons.arrow_back),
                      ),
                    ),
                    Tooltip(
                      message: l10n.nextEpisode,
                      child: IconButton(
                        onPressed: this.info?.nextEpisodeLink != null
                            ? () {
                                this.loadEpisodeInfo(
                                  this.info?.nextEpisodeLink,
                                  fomattedName,
                                );
                              }
                            : null,
                        icon: Icon(Icons.arrow_forward),
                      ),
                    ),
                  ]
                : [],
          ),
        ),
      ),
    );
  }

  Widget renderBody() {
    final l10n = AppLocalizations.of(context);
    if (this.info == null) {
      if (_failed) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(l10n.failedToLoad),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () =>
                    loadEpisodeInfo(widget.info?.link, widget.info?.name),
                icon: const Icon(Icons.refresh),
                label: Text(l10n.tryAgain),
              ),
            ],
          ),
        );
      }
      return Center(
        child: CircularProgressIndicator(),
      );
    } else if (this.info?.currentEpisode == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(l10n.failedToLoad),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () =>
                  loadEpisodeInfo(widget.info?.link, widget.info?.name),
              icon: const Icon(Icons.refresh),
              label: Text(l10n.tryAgain),
            ),
          ],
        ),
      );
    } else {
      final title = info?.animeName ?? info?.name ?? l10n.episode;
      return Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              children: <Widget>[
                ListTile(
                  title: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  subtitle: Text(
                    l10n.episodeNumber(info?.currentEpisode ?? '??'),
                    textAlign: TextAlign.center,
                  ),
                ),
                buildWatchStatus(),
                ListTile(
                  title: Text(l10n.serverList, textAlign: TextAlign.center),
                  subtitle: Center(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      children: renderServerList() ?? [],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SearchAnimeButton(name: fomattedName),
                ),
              ],
            ),
          ),
        ),
      );
    }
  }

  Widget buildWatchStatus() {
    return ValueListenableBuilder<int>(
      valueListenable: Global.historyNotifier,
      builder: (context, _, __) {
        final l10n = AppLocalizations.of(context);
        final entry = global.watchEntryFor(info?.currentEpisodeLink);
        if (entry == null) return const SizedBox.shrink();
        if (entry.done) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.check_circle, size: 18),
                const SizedBox(width: 6),
                Text(l10n.watched),
              ],
            ),
          );
        }
        if (entry.positionSec > 0) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.play_circle_outline, size: 18),
                const SizedBox(width: 6),
                Text(l10n.resumeAt(_formatSec(entry.positionSec))),
              ],
            ),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }

  bool get _canOpenExternal =>
      Util.isAndroid() || NativeBridge.supportsDesktopWebView;

  List<Widget>? renderServerList() {
    final l10n = AppLocalizations.of(context);
    return this.info?.servers.map((e) {
      final title = e.title ?? l10n.unknown;
      final chip = Tooltip(
        message: _canOpenExternal
            ? l10n.watchOnServerHold(title)
            : l10n.watchOnServer(title),
        child: ActionChip(
          onPressed: () => playServer(e),
          label: Text(title),
        ),
      );
      if (!_canOpenExternal) {
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: chip,
        );
      }
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: GestureDetector(
          onLongPress: () => _openExternal(e),
          child: chip,
        ),
      );
    }).toList();
  }

  /// Play [e] using the built-in player, unless the user asked to be prompted.
  void playServer(VideoServer e, {bool replace = false}) {
    if (_canOpenExternal && global.askPlayerChoice) {
      _showPlayerChoice(e, replace: replace);
      return;
    }
    _openInApp(e, replace: replace);
  }

  void _showPlayerChoice(VideoServer e, {required bool replace}) {
    showDialog(
      context: context,
      builder: (c) {
        final l10n = AppLocalizations.of(c);
        return AlertDialog(
          title: Text(l10n.videoPlayback, textAlign: TextAlign.center),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(c);
                  _openInApp(e, replace: replace);
                },
                child: Text(l10n.useBuiltInPlayer),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(c);
                  _openExternal(e, replace: replace);
                },
                child: Text(l10n.useOtherApps),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 16.0),
                child: Text(
                  l10n.builtInBlocksAds,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Watch with the in-app player.
  void _openInApp(VideoServer e, {bool replace = false}) {
    _addToHistory();
    final route = MaterialPageRoute(
      builder: (context) => WatchAnimePage(video: e),
      fullscreenDialog: true,
    );
    if (replace) {
      Navigator.pushReplacement(context, route);
    } else {
      Navigator.push(context, route);
    }
  }

  /// Hand the link off to another installed app or the browser.
  void _openExternal(VideoServer e, {bool replace = false}) {
    _addToHistory();
    final link = e.link;
    if (link != null) {
      if (Util.isAndroid()) {
        AndroidIntent(
          action: 'action_view',
          data: link,
        ).launch();
      } else {
        launchUrlString(link);
      }
    }
    if (replace && mounted) Navigator.pop(context);
  }

  /// Save this episode to watch history. The position starts at zero because
  /// the WebView player does not report one yet; the entry still groups and
  /// remembers which episode you last opened.
  ///
  /// The native player writes its own entry against the same [link] once it
  /// knows a real position, replacing this placeholder.
  void _addToHistory() {
    final link = info?.currentEpisodeLink;
    if (link == null) return;

    final existing = global.watchEntryFor(link);
    global.saveWatchEntry(WatchEntry(
      episodeLink: link,
      episodeName: info!.episodeName,
      // The show title, not the episode label that [name] carries.
      animeLink: info?.link,
      animeName: info?.animeName ?? info?.name,
      positionSec: existing?.positionSec ?? 0,
      durationSec: existing?.durationSec ?? 0,
      done: existing?.done ?? false,
    ));
  }
}
