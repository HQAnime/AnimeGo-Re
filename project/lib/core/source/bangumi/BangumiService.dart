import 'dart:convert';

import 'package:http/http.dart' as http;

/// Resolves Chinese titles from Bangumi's public search API.
///
/// The Chinese source (giriGiri) indexes titles in Chinese, while AniList's
/// airing schedule is English/romaji/Japanese. When a schedule item cannot be
/// found on the source directly, this gives it the Chinese title to try.
class BangumiService {
  BangumiService({http.Client? client}) : _client = client ?? http.Client();

  /// Shared instance used by the app.
  static final BangumiService instance = BangumiService();

  static const _endpoint = 'https://api.bgm.tv/search/subject/';

  final http.Client _client;
  final Map<String, String?> _cache = {};

  /// Best Chinese title for [title], or null when nothing matched.
  Future<String?> chineseTitle(String title) async {
    final query = title.trim();
    if (query.isEmpty) return null;
    final key = query.toLowerCase();
    if (_cache.containsKey(key)) return _cache[key];

    try {
      final uri = Uri.parse(
        '$_endpoint${Uri.encodeComponent(query)}'
        '?type=2&responseGroup=small&max_results=3',
      );
      final res = await _client.get(
        uri,
        headers: {
          'User-Agent': 'AnimeGo/1.4.0',
          'Accept': 'application/json',
        },
      );
      if (res.statusCode != 200) return _cache[key] = null;

      final decoded = jsonDecode(res.body);
      final list = decoded is Map ? decoded['list'] : null;
      if (list is! List) return _cache[key] = null;

      for (final item in list.whereType<Map>()) {
        final cn = item['name_cn']?.toString().trim();
        if (cn != null && cn.isNotEmpty) return _cache[key] = cn;
      }
      if (list.isNotEmpty && list.first is Map) {
        final name = (list.first as Map)['name']?.toString().trim();
        if (name != null && name.isNotEmpty) return _cache[key] = name;
      }
    } catch (_) {
      // A failed lookup is not fatal; the schedule falls back to search.
    }
    return _cache[key] = null;
  }
}
