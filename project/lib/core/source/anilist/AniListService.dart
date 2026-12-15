import 'dart:convert';

import 'package:animego/core/model/AiringEntry.dart';
import 'package:animego/core/model/CanonicalInfo.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Talks to the public AniList GraphQL API (no auth required).
///
/// Results are cached in memory so the same title is only resolved once per
/// app run. A client can be injected for tests.
class AniListService {
  AniListService({http.Client? client}) : _client = client ?? http.Client();

  /// Shared instance used by the app.
  static final AniListService instance = AniListService();

  static const _endpoint = 'https://graphql.anilist.co';

  static const _fields = 'id idMal title { romaji english } '
      'coverImage { large } description(asHtml: false) episodes status genres';

  final http.Client _client;
  final Map<String, CanonicalInfo?> _cache = {};
  final Map<String, List<AiringEntry>> _scheduleCache = {};

  /// Airing episodes for the week (Mon–Sun, local time) containing [now].
  ///
  /// One week is three AniList pages at fifty a page, so the result is kept in
  /// memory and written to prefs under the week's Monday. Reopening the app
  /// during the same week shows the schedule with no network call at all.
  Future<List<AiringEntry>> scheduleWeek({DateTime? now}) async {
    final local = now ?? DateTime.now();
    final monday = DateTime(local.year, local.month, local.day)
        .subtract(Duration(days: local.weekday - 1));
    final key = _scheduleKey(monday);
    if (_scheduleCache.containsKey(key)) return _scheduleCache[key]!;

    final prefs = await _prefs();
    if (prefs != null) {
      final cached = prefs.getString(key);
      if (cached != null) {
        try {
          final decoded = jsonDecode(cached) as List;
          final entries = decoded
              .whereType<Map<String, dynamic>>()
              .map(AiringEntry.fromJson)
              .toList();
          if (entries.isNotEmpty) {
            return _scheduleCache[key] = entries;
          }
        } catch (_) {
          // Bad cache: fall through to a fresh fetch.
        }
      }
    }

    final fetched = await _fetchWeek(monday);
    if (fetched.isNotEmpty) {
      _scheduleCache[key] = fetched;
      if (prefs != null) {
        try {
          await prefs.setString(
            key,
            jsonEncode(fetched.map((e) => e.toJson()).toList()),
          );
        } catch (_) {
          // Keeping it in memory is enough for this run.
        }
      }
    }
    return fetched;
  }

  String _scheduleKey(DateTime monday) {
    final m = monday.month.toString().padLeft(2, '0');
    final d = monday.day.toString().padLeft(2, '0');
    return 'AnimeGo:Schedule:${monday.year}-$m-$d';
  }

  Future<SharedPreferences?> _prefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  Future<List<AiringEntry>> _fetchWeek(DateTime monday) async {
    final from = monday.millisecondsSinceEpoch ~/ 1000;
    final to =
        monday.add(const Duration(days: 7)).millisecondsSinceEpoch ~/ 1000;
    const query = 'query (\$page: Int, \$from: Int, \$to: Int) { '
        'Page(page: \$page, perPage: 50) { '
        'pageInfo { hasNextPage } '
        'airingSchedules(airingAt_greater: \$from, airingAt_lesser: \$to, '
        'sort: TIME) { airingAt episode '
        'media { id title { romaji english native } '
        'coverImage { large } } } } }';

    final out = <AiringEntry>[];
    try {
      for (var page = 1; page <= 8; page++) {
        final res = await _client.post(
          Uri.parse(_endpoint),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'query': query,
            'variables': {'page': page, 'from': from - 1, 'to': to},
          }),
        );
        if (res.statusCode != 200) break;

        final decoded = jsonDecode(res.body);
        if (decoded is! Map<String, dynamic>) break;
        final pageData =
            (decoded['data'] as Map<String, dynamic>?)?['Page'];
        if (pageData is! Map<String, dynamic>) break;

        final schedules = pageData['airingSchedules'];
        if (schedules is List) {
          out.addAll(
            schedules
                .whereType<Map<String, dynamic>>()
                .map(AiringEntry.fromAniList),
          );
        }
        final hasNext = (pageData['pageInfo'] as Map<String, dynamic>?)
                ?['hasNextPage'] ==
            true;
        if (!hasNext) break;
      }
    } catch (_) {
      // Return whatever pages came back before the failure.
    }
    out.sort((a, b) => a.airingAt.compareTo(b.airingAt));
    return out;
  }

  /// Resolve the best AniList match for a title.
  Future<CanonicalInfo?> search(String title) {
    final key = 'q:${title.toLowerCase()}';
    if (_cache.containsKey(key)) return Future.value(_cache[key]);
    return _fetch(
      key,
      'query (\$search: String) { Media(search: \$search, type: ANIME) { '
      '$_fields } }',
      {'search': title},
    );
  }

  /// Resolve a specific AniList id.
  Future<CanonicalInfo?> byId(int id) {
    final key = 'id:$id';
    if (_cache.containsKey(key)) return Future.value(_cache[key]);
    return _fetch(
      key,
      'query (\$id: Int) { Media(id: \$id, type: ANIME) { $_fields } }',
      {'id': id},
    );
  }

  Future<CanonicalInfo?> _fetch(
    String cacheKey,
    String query,
    Map<String, dynamic> variables,
  ) async {
    try {
      final res = await _client.post(
        Uri.parse(_endpoint),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'query': query, 'variables': variables}),
      );
      if (res.statusCode != 200) return _cache[cacheKey] = null;
      final decoded = jsonDecode(res.body);
      if (decoded is! Map<String, dynamic>) return _cache[cacheKey] = null;
      final media = (decoded['data'] as Map<String, dynamic>?)?['Media'];
      if (media is! Map<String, dynamic>) return _cache[cacheKey] = null;
      return _cache[cacheKey] = CanonicalInfo.fromAniList(media);
    } catch (e) {
      return _cache[cacheKey] = null;
    }
  }
}
