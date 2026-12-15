import 'package:animego/core/http/RequestService.dart';
import 'package:animego/core/model/AnimeDetailedInfo.dart';
import 'package:animego/core/model/AnimeInfo.dart';
import 'package:animego/core/model/BasicAnime.dart';
import 'package:animego/core/model/EpisodeSection.dart';
import 'package:animego/core/model/EpisodelInfo.dart';
import 'package:animego/core/model/OneEpisodeInfo.dart';
import 'package:animego/core/model/VideoServer.dart';
import 'package:animego/core/source/AnimeSource.dart';
import 'package:animego/core/source/girigiri/GirigiriParser.dart';
import 'package:http/http.dart' as http;

/// giriGiriLove, a Chinese anime site.
///
/// Search and detail are plain JSON, so there is no HTML parsing and no
/// Cloudflare bridge. Episode links come straight out of `vod_play_url` as
/// direct video files, which makes this the simplest source in the app to
/// play back natively.
class GirigiriSource extends AnimeSource {
  GirigiriSource({
    String baseUrl = 'https://m3u8.girigirilove.com/',
    http.Client? client,
  })  : _baseUrl = _normalize(baseUrl),
        _client = client;

  late String _baseUrl;

  /// Only set by tests. Null means [RequestService] makes its own client.
  final http.Client? _client;

  static const _pageSize = 24;

  /// How many list pages [_nameFor] walks looking for a title. The video url
  /// carries no name, so it is matched against the newest titles' play lists.
  static const _nameLookupPages = 3;

  static String _normalize(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return 'https://m3u8.girigirilove.com/';
    return trimmed.endsWith('/') ? trimmed : '$trimmed/';
  }

  @override
  String get id => 'girigiri';

  @override
  String get name => 'giriGiri';

  @override
  SourceKind get kind => SourceKind.streaming;

  @override
  bool get supportsBrowse => true;

  @override
  bool get supportsSearch => true;

  @override
  bool get isConfigurable => true;

  @override
  bool get prefersNativeTitles => true;

  @override
  String get baseUrl => _baseUrl;

  @override
  void updateBaseUrl(String url) => _baseUrl = _normalize(url);

  RequestService get _http => RequestService(
        sourceId: id,
        baseUrl: baseUrl,
        client: _client,
      );

  /// The list endpoint. `offset` pages through the result set.
  Future<List<AnimeInfo>> _list(
    String query,
    int page, {
    String? vodClass,
  }) async {
    final offset = (page - 1) * _pageSize;
    final filter = vodClass == null
        ? ''
        : '&vod_class=${Uri.encodeComponent(vodClass)}';
    final res = await _http.get(
      'api.php/Vod/get_list?vod_name=${Uri.encodeComponent(query)}'
      '&offset=$offset&limit=$_pageSize$filter',
    );
    if (res == null || res.statusCode != 200) return [];
    return GirigiriParser.parseList(res.body);
  }

  /// English genre names mapped to giriGiri's Chinese `vod_class` values
  /// (`api.php/Vod/get_class`). The API filters by the Chinese class, so
  /// searching the English name returned nothing.
  static const _genreClasses = <String, String>{
    'Action': '动作',
    'Adventure': '冒险',
    'Cars': '运动',
    'Comedy': '喜剧',
    'Dementia': '悬疑',
    'Demons': '奇幻',
    'Drama': '剧情',
    'Ecchi': '后宫',
    'Fantasy': '奇幻',
    'Game': '异世界',
    'Harem': '后宫',
    'Historical': '剧情',
    'Horror': '恐怖',
    'Josei': '爱情',
    'Kids': '喜剧',
    'Magic': '魔法少女',
    'Martial Arts': '动作',
    'Mecha': '机甲',
    'Military': '战争',
    'Music': '音乐',
    'Mystery': '悬疑',
    'Parody': '喜剧',
    'Police': '动作',
    'Psychological': '悬疑',
    'Romance': '爱情',
    'Samurai': '动作',
    'School': '校园',
    'Sci-Fi': '科幻',
    'Seinen': '剧情',
    'Shoujo': '乙女',
    'Shoujo Ai': '百合',
    'Shounen': '热血',
    'Shounen Ai': '爱情',
    'Slice of Life': '日常',
    'Space': '科幻',
    'Sports': '运动',
    'Super Power': '热血',
    'Supernatural': '奇幻',
    'Thriller': '悬疑',
    'Vampire': '恐怖',
    'Yaoi': '爱情',
    'Yuri': '百合',
  };

  @override
  Future<List<AnimeInfo>> browse(BrowseKind kind, {int page = 1}) {
    // The API has no per-feed endpoints, so the browse tabs all show the
    // newest titles. Seasonal and movie are not distinguishable here.
    return _list('', page);
  }

  @override
  Future<List<AnimeInfo>> search(String keyword, {int page = 1}) =>
      _list(keyword, page);

  @override
  Future<List<AnimeInfo>> category(String categoryLink, {int page = 1}) =>
      _list(categoryLink, page);

  @override
  Future<List<AnimeInfo>> genre(String genre, {int page = 1}) {
    final name = genre.trim();
    // Detail pages hand back the Chinese tags directly; GenreList hands back
    // English names. Accept both.
    final vodClass = _genreClasses[name] ??
        (_genreClasses.containsValue(name) ? name : null);
    if (vodClass == null) return Future.value([]);
    return _list('', page, vodClass: vodClass);
  }

  @override
  Future<AnimeDetailedInfo?> detail(BasicAnime anime) async {
    final id = anime.link;
    if (id == null) return null;
    final res = await _http.get('api.php/Vod/get_detail?vod_id=$id');
    if (res == null || res.statusCode != 200) return null;
    return GirigiriParser.parseDetail(res.body);
  }

  @override
  Future<List<EpisodeInfo>> episodes(EpisodeSection section) async {
    final id = section.payload;
    if (id == null) return [];
    final res = await _http.get('api.php/Vod/get_detail?vod_id=$id');
    if (res == null || res.statusCode != 200) return [];
    final playUrl = GirigiriParser.playUrlOf(res.body);
    if (playUrl == null) return [];
    return GirigiriParser.parsePlayUrl(playUrl);
  }

  @override
  Future<OneEpisodeInfo?> episode(BasicAnime episode) async {
    final link = episode.link;
    if (link == null) return null;

    // The show title is not in the video url, so it has to come from the same
    // detail request that produced the play list. Without it history showed
    // just the episode number ("3") with no idea which anime it belonged to.
    final label = _labelOf(episode);
    // One scan gives both the show title and the ordered play list, so asking
    // for them separately would walk the catalogue twice.
    final found = await _findShow(link);
    final playlist = found?.playlist ?? const [];

    // The play list is ordered, so the neighbours are simply the rows either
    // side of this one. Without them the player had nowhere to go when an
    // episode ended.
    final index = playlist.indexWhere((e) => e.link == link);
    final prev = index > 0 ? playlist[index - 1] : null;
    final next =
        index >= 0 && index < playlist.length - 1 ? playlist[index + 1] : null;

    // The link is already the video file, so it is offered as a single server
    // that is not an embed page. Returning no servers here left the episode
    // unplayable: the chip row renders from this list and would be empty.
    //
    // currentEpisode drives the "Episode 01" app bar title. There is no number
    // in the url to read, so it comes from the label the parser put on the row
    // (the `01` in `01$<url>`). Leaving it null made the title read "Episode ??".
    return OneEpisodeInfo.create(
      name: episode.name,
      link: link,
      animeName: found?.name,
      currentEpisode: label,
      currentEpisodeLink: link,
      prevEpisodeLink: prev?.link,
      nextEpisodeLink: next?.link,
      servers: [
        VideoServer.create(
          title: 'giriGiri',
          link: link,
          isEmbed: false,
          // Lets the native player resume and save against this episode.
          // The player writes this straight into history on dispose, so it has
          // to be the finished title rather than a raw label — wrapping it in
          // brackets here produced "[[02] SAO] SAO" once History fed it back.
          episodeLink: link,
          episodeName: _historyTitle(found?.name, label),
          // Without these the player saves a null show name and history
          // groups the episode under its own title instead of the show.
          animeLink: link,
          animeName: found?.name,
          prevEpisodeLink: prev?.link,
          nextEpisodeLink: next?.link,
        ),
      ],
    );
  }

  /// Finds the show a video link belongs to, along with its ordered play list.
  ///
  /// A video url carries no title, so this asks the list endpoint for the
  /// newest titles and checks each one's play list for [link]. Bounded to a
  /// few pages: an episode that is not among the newest simply gets nothing
  /// rather than hanging on a full catalogue scan.
  Future<_FoundShow?> _findShow(String link) async {
    for (var page = 1; page <= _nameLookupPages; page++) {
      final res = await _http.get(
        'api.php/Vod/get_list?vod_name=&offset=${(page - 1) * _pageSize}'
        '&limit=$_pageSize',
      );
      if (res == null || res.statusCode != 200) return null;

      for (final row in GirigiriParser.parseList(res.body)) {
        final playUrl = await _playUrlOf(row.link);
        if (playUrl == null) continue;

        final playlist = GirigiriParser.parsePlayUrl(playUrl);
        if (playlist.any((e) => e.link == link)) {
          return _FoundShow(name: row.name, playlist: playlist);
        }
      }
    }
    return null;
  }

  /// The raw play url string for a vod id, or null when it cannot be read.
  Future<String?> _playUrlOf(String? vodId) async {
    if (vodId == null) return null;
    final res = await _http.get('api.php/Vod/get_detail?vod_id=$vodId');
    if (res == null || res.statusCode != 200) return null;
    return GirigiriParser.playUrlOf(res.body);
  }

  /// The title history shows for this episode, e.g. `[01] 鬼灭之刃`.
  ///
  /// Mirrors [OneEpisodeInfo.episodeName] because the native player builds its
  /// own entry from these fields and would otherwise write a different string
  /// than the one EpisodePage saved for the same episode.
  static String? _historyTitle(String? show, String? label) {
    if (show == null || show.isEmpty) return label;
    if (label == null || label.isEmpty) return show;
    return '[$label] $show';
  }

  /// The episode number for the app bar. [episode] carries it as its name,
  /// since that is what `parsePlayUrl` split out of `01$<url>`. When a caller
  /// only has a link, fall back to the digits in the filename so the title
  /// still says something useful instead of "??".
  String? _labelOf(BasicAnime episode) {
    final name = episode.name?.trim();
    if (name != null && name.isNotEmpty) return name;

    final file = Uri.tryParse(episode.link ?? '')?.pathSegments.lastOrNull;
    if (file == null) return null;
    final digits = RegExp(r'\d+').firstMatch(file)?.group(0);
    return digits;
  }

  @override
  String toString() => 'GirigiriSource($id)';
}

/// A show found by matching a video link against the newest titles.
class _FoundShow {
  const _FoundShow({required this.name, required this.playlist});

  final String? name;

  /// In play order, so neighbours can be read off either side of an episode.
  final List<EpisodeInfo> playlist;
}
