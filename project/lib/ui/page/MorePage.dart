import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/ui/page/Favourite.dart';
import 'package:animego/ui/page/NyaaPage.dart';
import 'package:animego/ui/page/Settings.dart';
import 'package:material_ui/material_ui.dart';

/// Extras that are not day-to-day destinations: favourites, torrents,
/// settings. Kept as a list so adding another tool is one tile.
class MorePage extends StatelessWidget {
  const MorePage({Key? key}) : super(key: key);

  void _open(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.more)),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.favorite),
            title: Text(l10n.favourites),
            subtitle: Text(l10n.favouritesSubtitle),
            onTap: () => _open(context, const Favourite()),
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: Text(l10n.nyaaTorrents),
            subtitle: Text(l10n.nyaaSubtitle),
            onTap: () => _open(context, const NyaaPage()),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.settings),
            title: Text(l10n.settings),
            subtitle: Text(l10n.settingsSubtitle),
            onTap: () => _open(context, const Settings()),
          ),
        ],
      ),
    );
  }
}
