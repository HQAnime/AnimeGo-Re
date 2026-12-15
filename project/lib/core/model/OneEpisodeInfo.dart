import 'package:animego/core/model/BasicAnime.dart';
import 'package:animego/core/model/VideoServer.dart';

/// This only includes info for a `single` episode, like video sources and more
class OneEpisodeInfo extends BasicAnime {
  String? category;
  String? categoryLink;

  /// The show this episode belongs to, when the source knows it.
  ///
  /// [BasicAnime.name] carries the episode label for most sources, so history
  /// needs somewhere else to put the title. Null when a caller only had a link
  /// and no detail fetch happened.
  String? animeName;

  String? currentEpisode;
  String? currentEpisodeLink;
  String? prevEpisodeLink;
  String? nextEpisodeLink;

  /// What history shows for this episode, e.g. `[03] Demon Slayer`.
  ///
  /// [BasicAnime.name] is the episode label for most sources, so it is only a
  /// fallback when there is no show title at all — using it otherwise produced
  /// `"[01] 01"` on giriGiri, where the label and the title are both "01".
  String get episodeName {
    final show = animeName;
    if (show == null || show.isEmpty) return currentEpisode ?? 'Unknown';
    final ep = currentEpisode;
    return ep == null ? show : '[$ep] $show';
  }

  List<VideoServer> servers = [];

  /// Only need to save current episode
  @override
  Map<String, dynamic> toJson() => {
        'name': name,
        'link': link,
        'currentEpisode': currentEpisode,
      };

  OneEpisodeInfo.fromJson(Map<String, dynamic> json)
      : this.currentEpisode = json['currentEpisode'],
        super.fromJson(json);

  /// The only way to build this; sources pass the fields they resolved.
  OneEpisodeInfo.create({
    String? name,
    String? link,
    this.category,
    this.categoryLink,
    this.animeName,
    this.currentEpisode,
    this.currentEpisodeLink,
    this.prevEpisodeLink,
    this.nextEpisodeLink,
    List<VideoServer>? servers,
  }) : super.fromJson(null) {
    this.name = name;
    this.link = link;
    if (servers != null) this.servers = servers;
  }
}
