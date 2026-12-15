/// One watched episode, with enough state to resume it later.
///
/// The old history only stored a name and a link, so it could tell you that
/// you opened an episode but never where you stopped. This keeps the position
/// and the duration as well.
class WatchEntry {
  /// The episode page this entry points at. Also the identity of the entry,
  /// so two entries for the same episode never pile up.
  final String episodeLink;

  /// What the episode is called, e.g. `[12] Naruto`.
  final String episodeName;

  /// The anime this episode belongs to, used to group the list.
  final String? animeLink;
  final String? animeName;

  int positionSec;
  int durationSec;
  bool done;
  final DateTime updatedAt;

  WatchEntry({
    required this.episodeLink,
    required this.episodeName,
    this.animeLink,
    this.animeName,
    this.positionSec = 0,
    this.durationSec = 0,
    this.done = false,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  /// How far through the episode we are. Zero when the duration is unknown,
  /// because a wrong percentage is worse than no percentage.
  double get progress => durationSec > 0 ? positionSec / durationSec : 0.0;

  /// Episodes of the same show share a group header. Titles differ only by
  /// their episode marker, so stripping it gives us the key.
  String get groupKey {
    final title = WatchEntry.animeTitle(animeName ?? episodeName);
    if (title != null && title.isNotEmpty) {
      return title.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
    }
    return animeLink ?? episodeLink;
  }

  String get groupTitle =>
      WatchEntry.animeTitle(animeName ?? episodeName) ?? episodeName;

  // Episode markers vary a lot between sources. These cover the bracketed
  // numbers and the Chinese/Japanese suffixes we actually see in feeds.
  static final _episodeMarker = RegExp(r'\s*第\s*\d+(\.\d+)?\s*[話话集].*$');
  static final _leadingEpisodeNumber =
      RegExp(r'^\s*[\[【(（]\s*\d+(\.\d+)?\s*[\]】)）]\s*');
  static final _trailingEpisodeNumber =
      RegExp(r'\s*[\[【(（]\s*\d+(\.\d+)?\s*[\]】)）]\s*$');

  /// The episode title without its number, or null when nothing is left.
  static String? animeTitle(String episodeTitle) {
    final stripped = episodeTitle
        .replaceAll(_leadingEpisodeNumber, '')
        .replaceAll(_trailingEpisodeNumber, '')
        .replaceAll(_episodeMarker, '')
        .trim();
    return stripped.isEmpty ? null : stripped;
  }

  /// The episode number out of a title like `[02] SAO`, or the whole string
  /// when it carries no leading number.
  ///
  /// Reopening from history has to hand back the number, not the finished
  /// title: a source that rebuilds its own title from what it is given wrapped
  /// it again into `[[02] SAO] SAO`.
  static String? episodeNumber(String episodeTitle) {
    final match = _leadingEpisodeNumber.firstMatch(episodeTitle);
    if (match == null) return episodeTitle;

    // The bracketed run itself, with the brackets taken off.
    final bracketed = match.group(0)!;
    final number = RegExp(r'[\d.]+').firstMatch(bracketed)?.group(0);
    return number ?? episodeTitle;
  }

  Map<String, dynamic> toJson() => {
        'episodeLink': episodeLink,
        'episodeName': episodeName,
        'animeLink': animeLink,
        'animeName': animeName,
        'positionSec': positionSec,
        'durationSec': durationSec,
        'done': done,
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory WatchEntry.fromJson(Map<String, dynamic> json) => WatchEntry(
        episodeLink: json['episodeLink'] as String,
        episodeName: json['episodeName'] as String? ?? '',
        animeLink: json['animeLink'] as String?,
        animeName: json['animeName'] as String?,
        positionSec: json['positionSec'] as int? ?? 0,
        durationSec: json['durationSec'] as int? ?? 0,
        done: json['done'] as bool? ?? false,
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
            DateTime.now(),
      );

  @override
  String toString() => 'WatchEntry($episodeName, $positionSec/$durationSec)';
}

/// Groups watched entries by anime, newest group first.
class WatchGroup {
  WatchGroup(this.title, this.entries);

  final String title;
  final List<WatchEntry> entries;
}

/// Builds the grouped list the history page shows.
///
/// Entries arrive most recent first, so a group keeps the order it was first
/// seen in and later episodes of the same show land back in that group.
List<WatchGroup> groupWatchHistory(List<WatchEntry> entries) {
  final groups = <WatchGroup>[];
  final indexByKey = <String, int>{};

  for (final entry in entries) {
    final key = entry.groupKey;
    final idx = indexByKey[key];
    if (idx == null) {
      indexByKey[key] = groups.length;
      groups.add(WatchGroup(entry.groupTitle, [entry]));
    } else {
      groups[idx].entries.add(entry);
    }
  }

  return groups;
}