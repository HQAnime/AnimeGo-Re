import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/model/AnimeInfo.dart';
import 'package:material_ui/material_ui.dart';

/// AnimeCard class
class AnimeCard extends StatelessWidget {
  const AnimeCard({
    Key? key,
    required this.info,
  }) : super(key: key);

  final AnimeInfo info;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = info.name ?? l10n.unknown;
    final episode = info.episode;
    final watch = l10n.watchButton(name, '');
    final tip = episode == null || episode.isEmpty
        ? watch
        : '$watch\n$episode';
    return Tooltip(
      message: tip,
      child: Column(
        children: <Widget>[
          // Expanded instead of AspectRatio so the image shrinks when the
          // cell is short (large text, wide screen). AspectRatio inside a
          // Column ignores remaining space and overflows.
          Expanded(
            child: info.coverImage != null
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      image: DecorationImage(
                        image: NetworkImage(info.coverImage!),
                        fit: BoxFit.cover,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    // Ink used to expand itself with a ConstrainedBox when
                    // it had no child; a bare DecoratedBox does not, so the
                    // fill has to come from an expanding child.
                    child: const SizedBox.expand(),
                  )
                : Container(
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.movie,
                      size: 40,
                      color: Colors.white54,
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: Text(
              info.name ?? l10n.unknown,
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w500),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // The badge fills the card width and grows with the text rather
          // than shrinking to its label. A fixed height clips large fonts;
          // a shrink-wrapped box leaves gaps either side. Padding plus a
          // full-width column handles both, and Expanded above absorbs the
          // extra height so nothing overflows.
          Padding(
            padding: const EdgeInsets.only(top: 6.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                color: Colors.blue,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                child: Text(
                  info.episode ?? '??',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
