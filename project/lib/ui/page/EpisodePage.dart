import 'package:android_intent_plus/android_intent.dart';
import 'package:animego/core/Global.dart';
import 'package:animego/core/Util.dart';
import 'package:animego/core/model/BasicAnime.dart';
import 'package:animego/core/model/OneEpisodeInfo.dart';
import 'package:animego/core/model/VideoServer.dart';
import 'package:animego/core/model/WatchEntry.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/AnimeDetailPage.dart';
import 'package:animego/ui/page/CategoryPage.dart';
import 'package:animego/ui/page/WatchAnimePage.dart';
import 'package:animego/ui/widget/LoadingSwitcher.dart';
import 'package:animego/ui/widget/SearchAnimeButton.dart';
import 'package:flutter/material.dart';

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

class _EpisodePageState extends State<EpisodePage>
    with SingleTickerProviderStateMixin {
  String? link;
  OneEpisodeInfo? info;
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
    setState(() {
      info = null;
    });

    final parser = SourceManager().active;
    parser.episode(BasicAnime(name, link)).then((info) {
      setState(() {
        this.info = info;
        this.fomattedName =
            info?.name?.split(RegExp(r"[^a-zA-Z0-9]")).join('+');
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          info == null
              ? 'Loading...'
              : 'Episode ${info?.currentEpisode ?? '??'}',
        ),
      ),
      body: LoadingSwitcher(
        loading: this.info == null,
        child: this.renderBody(),
        repeat: true,
      ),
      bottomNavigationBar: AnimatedOpacity(
        duration: Duration(milliseconds: 300),
        opacity: this.info != null ? 1 : 0,
        child: BottomAppBar(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: this.info != null
                ? <Widget>[
                    Tooltip(
                      message: 'Previous episode',
                      child: IconButton(
                        onPressed: this.info?.prevEpisodeLink != null
                            ? () {
                                this.loadEpisodeInfo(
                                  this.info?.prevEpisodeLink,
                                  // Keep the label so the app bar still has
                                  // something to read while it loads.
                                  fomattedName,
                                );
                              }
                            : null,
                        icon: Icon(Icons.arrow_back),
                      ),
                    ),
                    SearchAnimeButton(name: fomattedName),
                    Tooltip(
                      message: 'Next episode',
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
    if (this.info == null) {
      return Center(
        child: CircularProgressIndicator(),
      );
    } else if (this.info?.currentEpisode == null) {
      // Sometimes, it doesn't load properly
      return Center(
        child: Text('Failed to load. Please try again.'),
      );
    } else {
      return Center(
        child: SingleChildScrollView(
          child: Column(
            children: <Widget>[
              ListTile(
                title: Text('Anime Info', textAlign: TextAlign.center),
                subtitle: Text(
                  info?.name ?? 'No information',
                  textAlign: TextAlign.center,
                ),
                onTap: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => AnimeDetailPage(info: info),
                    ),
                  );
                },
              ),
              ListTile(
                title: Text('Category', textAlign: TextAlign.center),
                subtitle: Text(
                  info?.category ?? 'Unknown',
                  textAlign: TextAlign.center,
                ),
                onTap: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => CategoryPage(
                        url: info?.categoryLink,
                        title: info?.category,
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                title: Text('Server List', textAlign: TextAlign.center),
                subtitle: Center(
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    children: renderServerList() ?? [],
                  ),
                ),
              ),
              Text(
                'Please note that AnimeGo does not\nhave any controls over these sources\nVIDSTREAMING is the recommeneded source',
                textAlign: TextAlign.center,
              ),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Divider(),
              ),
              buildWatchStatus(),
            ],
          ),
        ),
      );
    }
  }

  Widget buildWatchStatus() {
    final watched = global.hasWatched(info?.currentEpisodeLink);
    return Column(
      children: [
        Text(watched ? 'You have watched this episode' : 'Not yet watched'),
        Icon(watched ? Icons.check : Icons.close)
      ],
    );
  }

  List<Widget>? renderServerList() {
    return this.info?.servers.map((e) {
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Tooltip(
          message: 'Watch on ${e.title} server',
          child: ActionChip(
            onPressed: () => playServer(e),
            label: Text(e.title ?? 'Unknown'),
          ),
        ),
      );
    }).toList();
  }

  /// Send [e] to whichever player makes sense on this platform.
  ///
  /// Android gets the choice between the built-in player and an external app,
  /// since it can hand the link off. Everywhere else there is no such option,
  /// so the in-app player is the only path — desktop used to fall through to
  /// `launchUrlString`, which opened a browser and skipped playback entirely.
  void playServer(VideoServer e) {
    if (!Util.isAndroid()) return openInAppPlayer(e);

    // Show a dialog to ask whether users want to watch in app or not
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(
          'Video playback',
          textAlign: TextAlign.center,
        ),
        content: Wrap(
          alignment: WrapAlignment.spaceAround,
          spacing: 2,
          children: [
            ElevatedButton(
              onPressed: () => openInAppPlayer(e),
              child: Text('Use built-in player'),
            ),
            ElevatedButton(
              onPressed: () => openWithOtherApps(e),
              child: Text('Use other apps'),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 16.0),
              child: Text(
                'The built-in player has been improved to blocks all pop-ups & ads while other apps might have more advanced features',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Watch with in app player
  void openInAppPlayer(VideoServer e) {
    // Only android has the
    if (Util.isAndroid()) {
      Navigator.pop(context);
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => WatchAnimePage(video: e),
        fullscreenDialog: true,
      ),
    );

    _addToHistory();
  }

  /// Watch with in app player
  void openWithOtherApps(VideoServer e) {
    Navigator.pop(context);
    AndroidIntent(
      action: 'action_view',
      data: e.link,
    ).launch();

    _addToHistory();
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

    global.saveWatchEntry(WatchEntry(
      episodeLink: link,
      episodeName: info!.episodeName,
      // The show title, not the episode label that [name] carries.
      animeLink: info?.link,
      animeName: info?.animeName ?? info?.name,
      done: true,
    ));
  }
}
