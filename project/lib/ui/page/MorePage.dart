import 'package:animego/ui/page/Favourite.dart';
import 'package:animego/ui/page/NyaaPage.dart';
import 'package:animego/ui/page/Settings.dart';
import 'package:flutter/material.dart';

/// Extras that are not day-to-day destinations: favourites, torrents,
/// settings. Kept as a list so adding another tool is one tile.
class MorePage extends StatelessWidget {
  const MorePage({Key? key}) : super(key: key);

  void _open(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.favorite),
            title: const Text('Favourites'),
            subtitle: const Text('Anime you saved'),
            onTap: () => _open(context, Favourite()),
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('Nyaa Torrents'),
            subtitle: const Text('Browse releases by seeders'),
            onTap: () => _open(context, const NyaaPage()),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.settings),
            title: const Text('Settings'),
            subtitle: const Text('Source domain, appearance, updates'),
            onTap: () => _open(context, Settings()),
          ),
        ],
      ),
    );
  }
}
