import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/Global.dart';
import 'package:animego/core/model/BasicAnime.dart';
import 'package:animego/core/model/WatchEntry.dart';
import 'package:animego/ui/page/EpisodePage.dart';
import 'package:material_ui/material_ui.dart';

/// Watch history, grouped by anime with the newest group first.
class History extends StatefulWidget {
  const History({
    Key? key,
    this.showAppBar = true,
  }) : super(key: key);

  final bool showAppBar;

  @override
  State<History> createState() => _HistoryState();
}

class _HistoryState extends State<History> {
  late List<WatchEntry> _entries = Global().historyList;

  @override
  void initState() {
    super.initState();
    Global.historyNotifier.addListener(_reload);
  }

  @override
  void dispose() {
    Global.historyNotifier.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    setState(() {
      _entries = Global().historyList;
    });
  }

  String _formatDuration(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final groups = groupWatchHistory(_entries);
    return Scaffold(
      appBar: widget.showAppBar ? AppBar(title: Text(l10n.watchHistory)) : null,
      body: groups.isEmpty
          ? Center(child: Text(l10n.noAnimeFound))
          : ListView.builder(
              itemCount: groups.length,
              itemBuilder: (c, i) => _buildGroup(groups[i]),
            ),
    );
  }

  Widget _buildGroup(WatchGroup group) {
    return ExpansionTile(
      leading: Icon(Icons.video_library),
      title: Text(group.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      children: group.entries.map(_buildTile).toList(growable: false),
    );
  }

  Widget _buildTile(WatchEntry entry) {
    final pct = (entry.progress * 100).toStringAsFixed(0);
    return ListTile(
      leading: Icon(
        entry.done ? Icons.check_circle : Icons.play_circle_outline,
      ),
      title: Text(entry.episodeName, maxLines: 1),
      subtitle: Text(_subtitleFor(entry, pct)),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (c) => EpisodePage(info: BasicAnime(
            // The episode number, not the finished title. [episodeName] reads
            // `[02] SAO`, and a source that rebuilds its own title from what it
            // is handed wrapped it again into `[[02] SAO] SAO`.
            WatchEntry.episodeNumber(entry.episodeName),
            entry.episodeLink,
          ))),
        );
      },
    );
  }

  /// Shows the position when we know it, and only the date when we do not.
  String _subtitleFor(WatchEntry entry, String pct) {
    if (entry.durationSec <= 0) return _formatDate(entry.updatedAt);
    return '${_formatDuration(entry.positionSec)} / '
        '${_formatDuration(entry.durationSec)} ($pct%)';
  }

  String _formatDate(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }
}