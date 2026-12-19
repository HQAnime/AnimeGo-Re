import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/model/AiringEntry.dart';
import 'package:animego/core/model/AnimeInfo.dart';
import 'package:animego/core/source/AnimeSource.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/core/source/anilist/AniListService.dart';
import 'package:animego/core/source/bangumi/BangumiService.dart';
import 'package:animego/ui/page/AnimeDetailPage.dart';
import 'package:animego/ui/page/SearchAnime.dart';
import 'package:animego/ui/widget/AnimeCard.dart';
import 'package:animego/ui/widget/AnimeGrid.dart';
import 'package:animego/ui/widget/FocusOutline.dart';
import 'package:animego/ui/widget/SourcePickerButton.dart';
import 'package:material_ui/material_ui.dart';

/// Weekly airing schedule, Monday through Sunday, opening on today.
///
/// Data comes from AniList's airing schedule and is grouped by the local
/// weekday. Tapping a show searches the active source for it and opens the
/// detail page, or falls back to search with the title filled in. Chinese
/// sources get a second try with the Chinese title from Bangumi.
class SchedulePage extends StatefulWidget {
  const SchedulePage({
    Key? key,
    this.service,
    this.bangumi,
  }) : super(key: key);

  /// Injectable for widget tests; defaults to the shared AniList client.
  final AniListService? service;

  /// Injectable for widget tests; defaults to the shared Bangumi client.
  final BangumiService? bangumi;

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  List<List<AiringEntry>>? _days;
  bool _loading = true;
  bool _failed = false;
  int? _openingMediaId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final service = widget.service ?? AniListService.instance;
    final entries = await service.scheduleWeek();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _failed = entries.isEmpty;
      _days = AiringEntry.groupByWeekday(entries);
    });
  }

  int get _todayIndex => DateTime.now().weekday - 1;

  Future<void> _open(AiringEntry entry) async {
    if (_openingMediaId != null) return;
    setState(() => _openingMediaId = entry.mediaId);

    final source = SourceManager().active;
    final titles = _titlesFor(source, entry);
    AnimeInfo? hit;
    String? fallback;

    for (final title in titles) {
      final results = await _search(source, title);
      if (results.isNotEmpty) {
        hit = results.first;
        break;
      }
    }

    if (hit == null && source.prefersNativeTitles) {
      // Chinese sites index Chinese titles; AniList has English/romaji/Japanese
      // only. Look up a Chinese title before giving up.
      final bangumi = widget.bangumi ?? BangumiService.instance;
      for (final title in titles) {
        final cn = await bangumi.chineseTitle(title);
        if (cn == null || titles.contains(cn)) continue;
        fallback = cn;
        final results = await _search(source, cn);
        if (results.isNotEmpty) {
          hit = results.first;
          break;
        }
      }
    }

    if (!mounted) return;
    setState(() => _openingMediaId = null);

    if (hit != null) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => AnimeDetailPage(info: hit)),
      );
    } else {
      // Nothing matched automatically; let the user retry on the search page
      // with the title already filled in.
      final query = fallback ?? (titles.isEmpty ? entry.title : titles.first);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SearchAnime(initialQuery: query),
        ),
      );
    }
  }

  Future<List<AnimeInfo>> _search(AnimeSource source, String title) async {
    try {
      return await source.search(title);
    } catch (_) {
      return const [];
    }
  }

  /// Titles in the order the active source is most likely to know them.
  /// Chinese sites do better with the native title than the English one.
  List<String> _titlesFor(AnimeSource source, AiringEntry entry) {
    final titles = entry.searchTitles;
    if (!source.prefersNativeTitles) return titles;
    return titles.reversed.toList(growable: false);
  }

  String _timeOf(AiringEntry entry) {
    final at = entry.airsAt;
    final h = at.hour.toString().padLeft(2, '0');
    final m = at.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// The blue badge text: air time and episode, e.g. `01:00 Ep11`.
  String _badgeOf(AiringEntry entry) {
    final episode = entry.episode;
    return episode == null
        ? _timeOf(entry)
        : '${_timeOf(entry)} Ep$episode';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.schedule)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_failed || _days == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.schedule)),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(l10n.scheduleLoadFailed),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: Text(l10n.tryAgain),
              ),
            ],
          ),
        ),
      );
    }

    final days = _days!;
    return DefaultTabController(
      length: 7,
      initialIndex: _todayIndex,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.schedule),
          actions: const [
            SourcePickerButton(),
            SizedBox(width: 8),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (var i = 0; i < 7; i++)
                Tab(text: l10n.weekdayNames.split('|')[i]),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            for (var i = 0; i < 7; i++) _buildDay(days[i]),
          ],
        ),
      ),
    );
  }

  Widget _buildDay(List<AiringEntry> entries) {
    if (entries.isEmpty) {
      return Center(
        child: Text(AppLocalizations.of(context).nothingAiring),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        return GridView.builder(
          padding: const EdgeInsets.only(top: 6),
          gridDelegate:
              AnimeGridDelegate.of(context, constraints.maxWidth),
          itemCount: entries.length,
          itemBuilder: (context, index) =>
              _buildCard(entries[index], index),
        );
      },
    );
  }

  Widget _buildCard(AiringEntry entry, int index) {
    final opening = _openingMediaId == entry.mediaId;
    final info = AnimeInfo.create(
      name: entry.title,
      link: '${entry.mediaId}',
      coverImage: entry.cover,
      episode: _badgeOf(entry),
      detailed: true,
    );

    return Padding(
      padding: const EdgeInsets.all(6.0),
      child: FocusOutline(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          autofocus: index == 0,
          onTap: () => _open(entry),
          child: Stack(
            children: [
              AnimeCard(info: info),
              if (opening)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.black38,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
