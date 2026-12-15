import 'dart:convert';

import 'package:animego/core/model/AnimeDetailedInfo.dart';
import 'package:animego/core/model/AnimeGenre.dart';
import 'package:animego/core/model/AnimeInfo.dart';
import 'package:animego/core/model/EpisodeSection.dart';
import 'package:animego/core/model/EpisodelInfo.dart';

/// Parses the JSON that `girigirilove.com` returns.
///
/// The site is a MacCMS style API. Search and detail both come back as JSON,
/// so there is no HTML to scrape here. Everything is under an `info` key and
/// a `code` of 1 means success.
class GirigiriParser {
  const GirigiriParser._();

  /// Decode a search or browse response into cards.
  ///
  /// [limit] is the page size the request asked for; the API also returns a
  /// `total` we ignore, since paging is done with an offset upstream.
  static List<AnimeInfo> parseList(String body) {
    final rows = _rows(body);
    // Growable: AnimeGrid calls removeWhere on whatever a source returns.
    return rows.map(_toCard).toList();
  }

  /// Decode a detail response. Returns null when the payload is unusable.
  static AnimeDetailedInfo? parseDetail(String body) {
    final info = _info(body);
    if (info == null) return null;

    final name = info['vod_name']?.toString();
    final id = info['vod_id'];
    if (name == null || id == null) return null;

    return AnimeDetailedInfo.create(
      image: _absoluteImage(info['vod_pic']?.toString()),
      name: name,
      summary: _plainText(info['vod_content']?.toString()),
      category: _joinTags(info['vod_class']),
      genre: _genres(info['vod_class']),
      released: info['vod_year']?.toString(),
      status: info['vod_remarks']?.toString(),
      // One section holding the whole play list. The payload is the vod id so
      // [GirigiriSource.episodes] can re-fetch it.
      episodes: [
        EpisodeSection.create(
          episodeStart: '1',
          episodeEnd: '',
          payload: '$id',
        ),
      ],
      lastEpisode: info['vod_remarks']?.toString(),
    );
  }

  /// Turn `01$<url>#02$<url>` into episode rows.
  static List<EpisodeInfo> parsePlayUrl(String playUrl) {
    if (playUrl.trim().isEmpty) return [];
    final out = <EpisodeInfo>[];
    for (final part in playUrl.split('#')) {
      final trimmed = part.trim();
      if (trimmed.isEmpty) continue;
      // Label and link are split on the first `$` only; links never contain
      // one but a label could.
      final cut = trimmed.indexOf(r'$');
      final label = cut >= 0 ? trimmed.substring(0, cut) : '';
      final link = cut >= 0 ? trimmed.substring(cut + 1) : trimmed;
      if (link.isEmpty) continue;
      out.add(EpisodeInfo.create(name: label, link: link));
    }
    return out;
  }

  /// The play url field from a detail payload.
  static String? playUrlOf(String body) => _info(body)?['vod_play_url']?.toString();

  static List<Map<String, dynamic>> _rows(String body) {
    final info = _info(body);
    final rows = info?['rows'];
    if (rows is! List) return const [];
    // Growable: the grid filters this list in place after it arrives.
    return rows.whereType<Map<String, dynamic>>().toList();
  }

  static Map<String, dynamic>? _info(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map) return null;
      // Some endpoints wrap in `info`, a couple return the object directly.
      final info = decoded['info'];
      if (info is Map<String, dynamic>) return info;
      if (decoded['vod_id'] != null) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      // A blocked or truncated response is not JSON. Treat it as empty.
    }
    return null;
  }

  static AnimeInfo _toCard(Map<String, dynamic> row) {
    final name = row['vod_name']?.toString();
    final id = row['vod_id'];
    return AnimeInfo.create(
      name: name,
      // The card points at the detail page; the source rebuilds the api call
      // from this id.
      link: id == null ? null : '$id',
      coverImage: _absoluteImage(row['vod_pic']?.toString()),
      episode: row['vod_remarks']?.toString(),
      detailed: true,
    );
  }

  /// Detail responses return a relative `upload/...` path, search returns an
  /// absolute one. Normalise both to a full url.
  static String? _absoluteImage(String? pic) {
    if (pic == null || pic.isEmpty) return null;
    if (pic.startsWith('http')) return pic;
    return 'https://jpg.girigirilove.com/$pic';
  }

  /// The detail endpoint returns the synopsis as HTML, unlike every other
  /// field which is plain text. Reduce it to readable lines: block tags become
  /// newlines, entities are decoded, and any leftover tag is dropped.
  static String? _plainText(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;

    var text = raw
        // Break before the things that start a new paragraph or line.
        .replaceAllMapped(
          RegExp(r'</?(?:p|div|br|li)\b[^>]*>', caseSensitive: false),
          (m) => '\n',
        )
        // Everything else that is markup goes away.
        .replaceAll(RegExp(r'<[^>]*>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");

    // Collapse the whitespace the tag removal left behind.
    text = text
        .split('\n')
        .map((line) => line.replaceAll(RegExp(r'[ \t]+'), ' ').trim())
        .where((line) => line.isNotEmpty)
        .join('\n');

    return text.isEmpty ? null : text;
  }

  /// Split `恐怖,动作` into tappable genre chips.
  static List<AnimeGenre> _genres(String? raw) {
    if (raw == null || raw.trim().isEmpty) return [];
    return raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .map(AnimeGenre.new)
        .toList(growable: false);
  }

  /// `恐怖,动作` becomes `恐怖 · 动作` for a subtitle.
  static String? _joinTags(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    return raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .join(' · ');
  }
}