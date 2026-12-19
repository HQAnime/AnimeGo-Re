import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/source/AnimeSource.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/widget/AnimeGrid.dart';
import 'package:material_ui/material_ui.dart';

/// Currently airing / newest seasonal feed from the active source.
///
/// The old season chips pointed at Zoro-style `/sub-category/...` paths that
/// both current sources 404 on, so the page just uses the source's seasonal
/// browse feed. giriGiri has no season endpoint and returns its newest titles.
class SeasonalAnime extends StatelessWidget {
  const SeasonalAnime({
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).seasonal)),
      body: ValueListenableBuilder<String>(
        valueListenable: SourceManager.activeNotifier,
        builder: (context, activeId, _) {
          final source = SourceManager().active;
          return AnimeGrid(
            key: ValueKey(activeId),
            loadPage: (page) => source.browse(BrowseKind.seasonal, page: page),
          );
        },
      ),
    );
  }
}
