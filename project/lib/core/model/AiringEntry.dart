/// One airing episode from the weekly schedule.
///
/// Built from AniList's `airingSchedules` payload. Kept separate from
/// [CanonicalInfo] because the schedule only needs a title, a cover and a
/// time, and it carries one entry per airing episode rather than per anime.
class AiringEntry {
  final int mediaId;

  /// English title when AniList has one, else romaji, else native.
  final String title;
  final String? romaji;
  final String? native;
  final String? cover;

  /// Unix seconds when the episode airs.
  final int airingAt;
  final int? episode;

  const AiringEntry({
    required this.mediaId,
    required this.title,
    this.romaji,
    this.native,
    this.cover,
    required this.airingAt,
    this.episode,
  });

  DateTime get airsAt =>
      DateTime.fromMillisecondsSinceEpoch(airingAt * 1000);

  /// Titles to try when searching the active source, best first.
  ///
  /// AniList and the scrapers rarely agree on a single spelling, so the
  /// schedule search walks English, then romaji, then the native title.
  List<String> get searchTitles {
    final seen = <String>{};
    final out = <String>[];
    for (final raw in [title, romaji, native]) {
      final value = raw?.trim();
      if (value == null || value.isEmpty) continue;
      if (seen.add(value.toLowerCase())) out.add(value);
    }
    return out;
  }

  factory AiringEntry.fromAniList(Map<String, dynamic> json) {
    final media = _map(json['media']);
    final titles = _map(media['title']);
    final english = titles['english'] as String?;
    final romaji = titles['romaji'] as String?;
    final native = titles['native'] as String?;
    final cover = _map(media['coverImage'])['large'];
    return AiringEntry(
      mediaId: media['id'] as int? ?? 0,
      title: english ?? romaji ?? native ?? 'Unknown',
      romaji: romaji,
      native: native,
      cover: cover as String?,
      airingAt: json['airingAt'] as int? ?? 0,
      episode: json['episode'] as int?,
    );
  }

  /// Maps can come back as `Map<dynamic, dynamic>` when built by hand, so
  /// normalise instead of casting.
  static Map<String, dynamic> _map(Object? raw) =>
      raw is Map ? Map<String, dynamic>.from(raw) : const {};

  factory AiringEntry.fromJson(Map<String, dynamic> json) => AiringEntry(
        mediaId: json['mediaId'] as int? ?? 0,
        title: json['title'] as String? ?? 'Unknown',
        romaji: json['romaji'] as String?,
        native: json['native'] as String?,
        cover: json['cover'] as String?,
        airingAt: json['airingAt'] as int? ?? 0,
        episode: json['episode'] as int?,
      );

  Map<String, dynamic> toJson() => {
        'mediaId': mediaId,
        'title': title,
        'romaji': romaji,
        'native': native,
        'cover': cover,
        'airingAt': airingAt,
        'episode': episode,
      };

  /// Bucket [entries] into seven days, index 0 = Monday through 6 = Sunday.
  ///
  /// Each bucket is sorted by air time. Grouping uses the local timezone so
  /// the day a show appears under matches the user's clock.
  static List<List<AiringEntry>> groupByWeekday(List<AiringEntry> entries) {
    final days = List.generate(7, (_) => <AiringEntry>[]);
    for (final entry in entries) {
      final day = entry.airsAt.weekday - 1;
      if (day >= 0 && day < 7) days[day].add(entry);
    }
    for (final day in days) {
      day.sort((a, b) => a.airingAt.compareTo(b.airingAt));
    }
    return days;
  }
}
