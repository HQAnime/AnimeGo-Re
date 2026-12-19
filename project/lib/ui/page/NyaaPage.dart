import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/source/AnimeSource.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/widget/AnimeGrid.dart';
import 'package:material_ui/material_ui.dart';

/// Torrent releases from Nyaa, loaded only when opened.
///
/// Uses the Nyaa source directly rather than making it the active source, so
/// the streaming side of the app keeps working while this page is open.
class NyaaPage extends StatelessWidget {
  const NyaaPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final source = SourceManager().byId('nyaa');
    if (source == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.nyaaTorrents)),
        body: Center(child: Text(l10n.torrentUnavailable)),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.nyaaTorrents)),
      body: AnimeGrid(
        key: const ValueKey('nyaa'),
        torrent: true,
        loadPage: (page) => source.browse(BrowseKind.latest, page: page),
      ),
    );
  }
}
