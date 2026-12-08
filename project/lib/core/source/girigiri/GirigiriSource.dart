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

/// giriGiriLove, a Chinese anime site.
///
/// Search and detail are plain JSON, so there is no HTML parsing and no
/// Cloudflare bridge. Episode links come straight out of `vod_play_url` as
/// direct video files, which makes this the simplest source in the app to
/// play back natively.
class GirigiriSource extends AnimeSource {
  GirigiriSource({String baseUrl = 'https://m3u8.girigirilove.com/'})
      : _baseUrl = _normalize(baseUrl);

  late String _baseUrl;

  static const _pageSize = 24;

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
  String get baseUrl => _baseUrl;

  @override
  void updateBaseUrl(String url) => _baseUrl = _normalize(url);

  RequestService get _http => RequestService(sourceId: id, baseUrl: baseUrl);

  /// The list endpoint. `offset` pages through the result set.
  Future<List<AnimeInfo>> _list(String query, int page) async {
    final offset = (page - 1) * _pageSize;
    final res = await _http.get(
      'api.php/Vod/get_list?vod_name=${Uri.encodeComponent(query)}'
      '&offset=$offset&limit=$_pageSize',
    );
    if (res == null || res.statusCode != 200) return [];
    return GirigiriParser.parseList(res.body);
  }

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
  Future<List<AnimeInfo>> genre(String genre, {int page = 1}) =>
      _list(genre, page);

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
      currentEpisode: _labelOf(episode),
      currentEpisodeLink: link,
      servers: [
        VideoServer.create(
          title: 'giriGiri',
          link: link,
          isEmbed: false,
          // Lets the native player resume and save against this episode.
          episodeLink: link,
          episodeName: _labelOf(episode),
        ),
      ],
    );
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