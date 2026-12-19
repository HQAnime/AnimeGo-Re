import 'dart:math';

import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/Global.dart';
import 'package:animego/core/HtmlText.dart';
import 'package:animego/core/model/AnimeDetailedInfo.dart';
import 'package:animego/core/model/AnimeGenre.dart';
import 'package:animego/core/model/BasicAnime.dart';
import 'package:animego/core/model/EpisodeSection.dart';
import 'package:animego/core/model/EpisodelInfo.dart';
import 'package:animego/core/model/WatchEntry.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/CategoryPage.dart';
import 'package:animego/ui/page/EpisodePage.dart';
import 'package:animego/ui/page/GenrePage.dart';
import 'package:animego/ui/widget/FocusOutline.dart';
import 'package:animego/ui/widget/LoadingSwitcher.dart';
import 'package:animego/ui/widget/SearchAnimeButton.dart';
import 'package:animego/ui/widget/detail/AnimeDetailHeader.dart';
import 'package:animego/ui/widget/detail/EpisodeButtonList.dart';
import 'package:animego/ui/widget/detail/EpisodeSectionChips.dart';
import 'package:material_ui/material_ui.dart';

/// AnimeDetailPage class
class AnimeDetailPage extends StatefulWidget {
  const AnimeDetailPage({
    Key? key,
    required this.info,
  }) : super(key: key);

  final BasicAnime? info;

  @override
  _AnimeDetailPageState createState() => _AnimeDetailPageState();
}

class _AnimeDetailPageState extends State<AnimeDetailPage> {
  bool loading = true;
  bool loadingEpisode = false;
  AnimeDetailedInfo? info;
  List<EpisodeInfo> episodes = [];
  List<List<EpisodeInfo>> chunks = [];
  int chunkIndex = 0;
  String? currEpisode;
  bool isFavourite = false;

  final global = Global();
  final _currentKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    Global.historyNotifier.addListener(_onHistoryChanged);
    _loadDetail();
  }

  @override
  void dispose() {
    Global.historyNotifier.removeListener(_onHistoryChanged);
    super.dispose();
  }

  void _onHistoryChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadDetail() async {
    final target = widget.info;
    if (target == null) {
      setState(() => loading = false);
      return;
    }

    setState(() => loading = true);
    AnimeDetailedInfo? detail;
    try {
      detail = await SourceManager().detailWithFallback(target);
    } catch (_) {
      detail = null;
    }
    if (!mounted) return;

    setState(() {
      loading = false;
      info = detail;
      isFavourite = global.isFavourite(widget.info);
    });

    // Auto load if there is only one section.
    if (detail != null && detail.episodes.length == 1) {
      await _loadEpisodes(detail.episodes.first);
    }
  }

  Future<void> _loadEpisodes(EpisodeSection section) async {
    if (loadingEpisode) return;
    setState(() {
      loadingEpisode = true;
      currEpisode = section.episodeStart;
    });

    List<EpisodeInfo> list = [];
    try {
      list = await SourceManager().active.episodes(section);
    } catch (_) {
      list = [];
    }
    if (!mounted) return;

    final newChunks = chunkEpisodes(list);
    final last = _lastWatchedEntry(list);
    var startChunk = 0;
    if (last != null) {
      final idx = list.indexWhere((e) => e.link == last.episodeLink);
      if (idx >= 0) startChunk = idx ~/ 50;
    }

    setState(() {
      episodes = list;
      chunks = newChunks;
      chunkIndex =
          newChunks.isEmpty ? 0 : startChunk.clamp(0, newChunks.length - 1);
      loadingEpisode = false;
      // Long shows (Conan, One Piece) do not always carry a total on the
      // detail page. The loaded list is the real count, so use it to fix
      // the range label instead of leaving "1 -".
      if (list.isNotEmpty && (section.episodeEnd == null || section.episodeEnd!.isEmpty)) {
        section.episodeEnd = '${list.length}';
      }
      if (list.isNotEmpty &&
          (info?.lastEpisode == null || info!.lastEpisode!.isEmpty)) {
        info!.lastEpisode = '${list.length}';
      }
    });

    if (list.isNotEmpty) _scrollToCurrent();
  }

  void _scrollToCurrent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _currentKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.4,
          duration: const Duration(milliseconds: 300),
        );
      }
    });
  }

  String _normalize(String? value) =>
      (value ?? '').toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  bool _isSameAnime(WatchEntry entry) {
    final title = _normalize(info?.name ?? widget.info?.name);
    if (title.isEmpty) return false;
    final entryTitle = _normalize(
      entry.animeName ?? WatchEntry.animeTitle(entry.episodeName) ?? '',
    );
    return entryTitle == title;
  }

  /// Most recent history entry for this show, or one whose episode is in
  /// [list]. History is already ordered newest first.
  WatchEntry? _lastWatchedEntry(List<EpisodeInfo> list) {
    final links = list.map((e) => e.link).whereType<String>().toSet();
    for (final entry in global.historyList) {
      if (links.contains(entry.episodeLink) || _isSameAnime(entry)) {
        return entry;
      }
    }
    return null;
  }

  Map<String, WatchEntry> get _historyByLink => {
        for (final entry in global.historyList) entry.episodeLink: entry,
      };

  String? get _currentLink => _lastWatchedEntry(episodes)?.episodeLink;

  String _episodeLabel(EpisodeInfo episode, {int? index}) {
    final l10n = AppLocalizations.of(context);
    final name = episode.name?.trim() ?? '';
    if (name.isEmpty) {
      return index == null ? l10n.episode : l10n.episodeNumber('${index + 1}');
    }
    if (RegExp(r'^\d+$').hasMatch(name)) return l10n.episodeNumber(name);
    return name;
  }

  String _formatSec(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Widget? _buildContinueButton() {
    if (episodes.isEmpty) return null;

    final last = _lastWatchedEntry(episodes);
    final historyEpisode = last == null
        ? null
        : episodes.where((e) => e.link == last.episodeLink).firstOrNull;
    final target = historyEpisode ??
        (last != null
            ? EpisodeInfo.create(
                name: WatchEntry.episodeNumber(last.episodeName),
                link: last.episodeLink,
              )
            : episodes.first);

    final l10n = AppLocalizations.of(context);
    final label = _episodeLabel(target);
    final time = (last != null && !last.done && last.positionSec > 0)
        ? ' · ${_formatSec(last.positionSec)}'
        : '';
    final buttonLabel = last == null
        ? l10n.watchButton(label, time)
        : (last.done
            ? l10n.rewatchButton(label, time)
            : l10n.continueButton(label, time));

    final scheme = Theme.of(context).colorScheme;
    return FocusOutline(
      borderRadius: 24,
      child: FilledButton.icon(
        key: const Key('continue-button'),
        autofocus: true,
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
        ),
        onPressed: () => _openEpisode(target),
        icon: Icon(last != null && !last.done
            ? Icons.play_arrow
            : Icons.play_arrow_outlined),
        label: Text(buttonLabel),
      ),
    );
  }

  void _openEpisode(EpisodeInfo episode) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) {
        return EpisodePage(info: episode);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          loading ? l10n.loading : info?.status ?? l10n.error,
        ),
        actions: <Widget>[
          if (!loading && info != null) ...[
            SearchAnimeButton(
              name: info?.name ?? widget.info?.name,
              compact: true,
            ),
            IconButton(
              icon: Icon(
                isFavourite ? Icons.favorite : Icons.favorite_border,
              ),
              onPressed: toggleFavourite,
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: LoadingSwitcher(
          child: this.renderBody(),
          loading: this.loading,
        ),
      ),
    );
  }

  Widget renderBody() {
    if (loading) {
      return Center(
        child: CircularProgressIndicator(),
      );
    }
    if (info == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(AppLocalizations.of(context).couldNotLoadAnime),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _loadDetail,
              icon: const Icon(Icons.refresh),
              label: Text(AppLocalizations.of(context).tryAgain),
            ),
          ],
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1000;
        if (!wide) {
          return ListView(
            children: <Widget>[
              AnimeDetailHeader(
                info: info,
                action: _buildContinueButton(),
                genres: info?.genre ?? [],
                onGenreTap: openGenre,
                onCategoryTap: openCategory,
              ),
              ..._episodeWidgets(left: false),
              _summaryTile(),
              const SizedBox(height: 12),
            ],
          );
        }

        final leftWidth =
            (constraints.maxWidth * 0.40).clamp(500.0, 620.0).toDouble();
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: leftWidth,
                child: AnimeDetailHeader(
                  info: info,
                  action: _buildContinueButton(),
                  genres: info?.genre ?? [],
                  onGenreTap: openGenre,
                  onCategoryTap: openCategory,
                  fillHeight: true,
                  padding: EdgeInsets.zero,
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ..._episodeWidgets(left: true),
                    _summaryTile(alignLeft: true),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _episodeWidgets({required bool left}) {
    final alignment = left ? WrapAlignment.start : WrapAlignment.center;
    return <Widget>[
      _episodeListTitle(align: left ? TextAlign.left : TextAlign.center),
      if (loadingEpisode && chunks.isEmpty)
        const Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: CircularProgressIndicator(),
          ),
        )
      else if (chunks.isNotEmpty) ...[
        if (loadingEpisode) const LinearProgressIndicator(),
        EpisodeSectionChips(
          labels: [
            for (var i = 0; i < chunks.length; i++)
              '${i * 50 + 1} - ${min((i + 1) * 50, episodes.length)}',
          ],
          selectedIndex: chunkIndex,
          enabled: !loadingEpisode,
          alignment: alignment,
          onTap: (i) => setState(() => chunkIndex = i),
        ),
        EpisodeButtonList(
          episodes: chunks[chunkIndex],
          history: _historyByLink,
          currentLink: _currentLink,
          currentKey: _currentKey,
          alignment: alignment,
          onTap: _openEpisode,
        ),
      ] else if ((info?.episodes.length ?? 0) > 1)
        EpisodeSectionChips(
          labels: [
            for (final e in info!.episodes)
              if ((e.episodeEnd ?? '').isEmpty ||
                  e.episodeEnd == e.episodeStart)
                e.episodeStart ?? '?'
              else
                '${e.episodeStart} - ${e.episodeEnd}',
          ],
          selectedIndex: null,
          enabled: !loadingEpisode,
          alignment: alignment,
          onTap: (i) => _loadEpisodes(info!.episodes[i]),
        )
      else
        Padding(
          padding: const EdgeInsets.all(16),
          child: Align(
            alignment: left ? Alignment.centerLeft : Alignment.center,
            child: Text(AppLocalizations.of(context).noEpisodes),
          ),
        ),
    ];
  }

  Widget _summaryTile({bool alignLeft = false}) {
    final l10n = AppLocalizations.of(context);
    final align = alignLeft ? TextAlign.left : TextAlign.center;
    return ListTile(
      contentPadding:
          alignLeft ? const EdgeInsets.symmetric(horizontal: 4) : null,
      title: Text(
        l10n.summary,
        textAlign: align,
        style: const TextStyle(fontSize: 16),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          plainTextFromHtml(info?.summary) ?? l10n.noSummary,
          textAlign: align,
        ),
      ),
    );
  }

  Widget _episodeListTitle({TextAlign align = TextAlign.center}) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      child: Text(
        AppLocalizations.of(context).episodeList,
        textAlign: align,
        style: const TextStyle(fontSize: 16),
      ),
    );
  }

  void toggleFavourite() {
    if (isFavourite)
      global.removeFromFavourite(widget.info);
    else
      global.addToFavourite(widget.info);

    setState(() {
      isFavourite = !isFavourite;
    });
  }

  void openCategory() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) {
        return CategoryPage(
          url: info?.categoryLink,
          title: info?.category,
        );
      }),
    );
  }

  void openGenre(AnimeGenre genre) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) {
        return GenrePage(genre: genre);
      }),
    );
  }
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
