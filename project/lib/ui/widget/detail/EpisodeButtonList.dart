import 'dart:math';

import 'package:animego/core/model/EpisodelInfo.dart';
import 'package:animego/core/model/WatchEntry.dart';
import 'package:animego/ui/widget/FocusOutline.dart';
import 'package:material_ui/material_ui.dart';

/// Split [episodes] into chunks of at most [size] so long shows stay quick
/// to render and easy to scan.
List<List<EpisodeInfo>> chunkEpisodes(
  List<EpisodeInfo> episodes, {
  int size = 50,
}) {
  if (episodes.isEmpty) return [];
  final out = <List<EpisodeInfo>>[];
  for (var i = 0; i < episodes.length; i += size) {
    out.add(episodes.sublist(i, min(i + size, episodes.length)));
  }
  return out;
}

/// The wrap of episode buttons shown for the selected chunk.
class EpisodeButtonList extends StatelessWidget {
  const EpisodeButtonList({
    Key? key,
    required this.episodes,
    required this.onTap,
    this.history = const {},
    this.currentLink,
    this.currentKey,
    this.alignment = WrapAlignment.center,
  }) : super(key: key);

  final List<EpisodeInfo> episodes;
  final void Function(EpisodeInfo episode) onTap;

  /// Watch entries keyed by episode link, for watched/in-progress markers.
  final Map<String, WatchEntry> history;

  /// The last watched episode, highlighted and scrolled into view.
  final String? currentLink;
  final Key? currentKey;
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final primary = scheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Wrap(
        alignment: alignment,
        spacing: 8,
        runSpacing: 6,
        children: episodes
            .map(
              (episode) {
                final entry = history[episode.link];
                final isCurrent = episode.link == currentLink;
                final done = entry?.done ?? false;
                final inProgress =
                    !done && entry != null && entry.positionSec > 0;
                final background = done
                    ? Colors.green.shade700
                    : (isCurrent || inProgress)
                        ? Colors.orange.shade700
                        : primary;
                final label = episode.name ?? '??';
                return FocusOutline(
                  borderRadius: 18,
                  child: ElevatedButton(
                    key: isCurrent ? currentKey : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: background,
                      foregroundColor: background == primary
                          ? scheme.onPrimary
                          : Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => onTap(episode),
                    child: Text(done ? '✓ $label' : label),
                  ),
                );
              },
            )
            .toList(growable: false),
      ),
    );
  }
}
