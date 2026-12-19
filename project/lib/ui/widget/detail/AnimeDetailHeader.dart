import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/model/AnimeDetailedInfo.dart';
import 'package:animego/core/model/AnimeGenre.dart';
import 'package:animego/ui/widget/FocusOutline.dart';
import 'package:animego/ui/widget/detail/AnimeGenreChips.dart';
import 'package:material_ui/material_ui.dart';

/// The top part of the anime detail page: one cover, title, released and
/// episode info, genres and the main watch action.
class AnimeDetailHeader extends StatelessWidget {
  const AnimeDetailHeader({
    Key? key,
    required this.info,
    required this.genres,
    required this.onGenreTap,
    required this.onCategoryTap,
    this.action,
    this.fillHeight = false,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 8),
  }) : super(key: key);

  /// Whether the details column should spread to the cover height so the
  /// watch button lines up with the bottom of the cover.
  final bool fillHeight;

  final AnimeDetailedInfo? info;
  final List<AnimeGenre> genres;

  /// Outer padding around the header; zero when placed in a padded column.
  final EdgeInsetsGeometry padding;

  /// Called when a genre chip is pressed.
  final void Function(AnimeGenre genre) onGenreTap;

  /// Called when the category link is pressed.
  final VoidCallback onCategoryTap;

  /// The watch/continue button, shown beside the cover on wide screens and
  /// below the row on phones so its label has room.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final l10n = AppLocalizations.of(context);
        final available = constraints.maxWidth;
        final compact = available < 600;
        final inlineAction = available >= 420;
        final coverWidth = compact
            ? 124.0
            : (fillHeight ? 220.0 : (available < 480 ? 160.0 : 200.0));
        final titleStyle = Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: compact ? 20 : 24,
              fontWeight: FontWeight.w600,
            );

        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              info?.name ?? '',
              style: titleStyle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: <Widget>[
                _Meta(
                  label: l10n.released,
                  value: info?.released ?? l10n.unknown,
                ),
                _Meta(
                  label: l10n.episodeCountLabel,
                  value: info?.lastEpisode ?? l10n.unknown,
                ),
              ],
            ),
          ],
        );

        final hasGenres = genres.isNotEmpty;
        final genresSection = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (hasGenres) AnimeGenreChips(genres: genres, onTap: onGenreTap),
            if (_showCategoryLink()) ...[
              const SizedBox(height: 4),
              FocusOutline(
                borderRadius: 16,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: onCategoryTap,
                  icon: const Icon(Icons.category_outlined, size: 16),
                  label: Text(info!.category!),
                ),
              ),
            ],
          ],
        );
        final hasGenresSection = hasGenres || _showCategoryLink();
        final stretchAction = fillHeight && inlineAction && action != null;

        final detailsChildren = <Widget>[
          heading,
          if (stretchAction) ...[
            const Spacer(),
            if (hasGenresSection) genresSection,
            const Spacer(),
            SizedBox(width: double.infinity, child: action),
          ] else ...[
            if (hasGenresSection) ...[
              const SizedBox(height: 8),
              genresSection,
            ],
            if (inlineAction && action != null) ...[
              const SizedBox(height: 10),
              SizedBox(width: double.infinity, child: action),
            ],
          ],
        ];
        final details = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: detailsChildren,
        );

        final row = Row(
          crossAxisAlignment: stretchAction
              ? CrossAxisAlignment.stretch
              : CrossAxisAlignment.start,
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: coverWidth,
                height: coverWidth * 3 / 2,
                child: _cover(context),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: stretchAction
                  ? details
                  : Align(alignment: Alignment.topLeft, child: details),
            ),
          ],
        );

        return Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (stretchAction) IntrinsicHeight(child: row) else row,
              if (!inlineAction && action != null) ...[
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: action),
              ],
            ],
          ),
        );
      },
    );
  }

  bool _showCategoryLink() {
    final category = info?.category?.trim() ?? '';
    if (category.isEmpty) return false;
    final genreText =
        genres.map((genre) => genre.getAnimeGenreName()).join(' · ');
    return category != genreText;
  }

  Widget _cover(BuildContext context) {
    final image = info?.image;
    if (image == null || image.isEmpty) {
      return Container(
        key: const Key('detail-cover'),
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Center(child: Icon(Icons.image_not_supported)),
      );
    }
    return Image.network(
      image,
      key: const Key('detail-cover'),
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: const Center(child: Icon(Icons.image_not_supported)),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          TextSpan(
            text: '$label  ',
            style: TextStyle(color: color),
          ),
          TextSpan(
            text: value,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
