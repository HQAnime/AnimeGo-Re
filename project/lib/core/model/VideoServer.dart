class VideoServer {
  String? title;
  String? link;

  /// Whether [link] is a full player/embed page that should be opened as-is
  /// (as opposed to a link that still needs to find the video).
  bool isEmbed;

  /// Which episode this server belongs to, so a native player can resume and
  /// save progress against it. A source fills these in when it knows them;
  /// without them playback works but nothing is recorded.
  String? episodeLink;
  String? episodeName;
  String? animeLink;
  String? animeName;

  /// The episodes either side of this one, so a player can keep going without
  /// sending the user back to the episode list. Null at the ends of a show.
  String? prevEpisodeLink;
  String? nextEpisodeLink;

  /// The only way to build a server; sources pass the resolved link.
  VideoServer.create({
    this.title,
    this.link,
    this.isEmbed = false,
    this.episodeLink,
    this.episodeName,
    this.animeLink,
    this.animeName,
    this.prevEpisodeLink,
    this.nextEpisodeLink,
  });
}
