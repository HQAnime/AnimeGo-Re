import 'package:animego/core/model/AnimeGenre.dart';
import 'package:animego/ui/widget/FocusOutline.dart';
import 'package:material_ui/material_ui.dart';

/// Compact genre chips for the anime detail header.
class AnimeGenreChips extends StatelessWidget {
  const AnimeGenreChips({
    Key? key,
    required this.genres,
    required this.onTap,
  }) : super(key: key);

  final List<AnimeGenre> genres;
  final void Function(AnimeGenre genre) onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: genres
          .map(
            (genre) => FocusOutline(
              borderRadius: 8,
              child: ActionChip(
                label: Text(genre.getAnimeGenreName()),
                onPressed: () => onTap(genre),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}
