import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/Global.dart';
import 'package:animego/ui/page/AnimeDetailPage.dart';
import 'package:material_ui/material_ui.dart';

/// Favourite class
class Favourite extends StatelessWidget {
  const Favourite({
    Key? key,
    this.showAppBar = true,
  }) : super(key: key);

  final bool showAppBar;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final list = Global().favouriteList;
    return Scaffold(
      appBar: showAppBar ? AppBar(title: Text(l10n.favouriteAnime)) : null,
      body: list.isNotEmpty
          ? ListView.builder(
              itemCount: list.length,
              itemBuilder: (c, i) {
                final curr = list[i];
                return ListTile(
                  title: Text(curr?.name ?? l10n.unknown),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (c) => AnimeDetailPage(info: curr),
                      ),
                    );
                  },
                );
              },
            )
          : Center(
              child: Text(l10n.noAnimeFound),
            ),
    );
  }
}
