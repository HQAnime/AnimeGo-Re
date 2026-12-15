import 'dart:async';

import 'package:animego/core/source/AnimeSource.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/Movie.dart';
import 'package:animego/ui/page/PopularAnime.dart';
import 'package:animego/ui/page/SeasonalAnime.dart';
import 'package:animego/ui/page/WebSourcePage.dart';
import 'package:animego/ui/widget/AnimeGrid.dart';
import 'package:animego/ui/widget/GenreList.dart';
import 'package:animego/ui/widget/SourcePickerButton.dart';
import 'package:flutter/material.dart';

/// Search and browse past anime on the active source.
///
/// The search field sits where the title would be, so typing is the first
/// thing you can do here. Before a query there are browse shortcuts for
/// seasonal, movies, popular, genres and the torrent list.
class ListPage extends StatefulWidget {
  const ListPage({Key? key}) : super(key: key);

  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> {
  final _controller = TextEditingController();
  String _query = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      if (_query.isNotEmpty) setState(() => _query = '');
      return;
    }
    // Slightly longer than Kazumi's 200 ms so typing a title does not fire a
    // search for every keystroke.
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _query = trimmed);
    });
  }

  void _submit(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    setState(() => _query = trimmed.length < 2 ? '' : trimmed);
  }

  void _open(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: SourceManager.activeNotifier,
      builder: (context, activeId, _) {
        final source = SourceManager().active;
        return Scaffold(
          appBar: AppBar(
            title: TextField(
              controller: _controller,
              autocorrect: false,
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration.collapsed(
                hintText: 'Search anime',
              ),
              onChanged: _onChanged,
              onSubmitted: _submit,
            ),
            actions: const [
              SourcePickerButton(),
              SizedBox(width: 8),
            ],
          ),
          body: _buildBody(activeId, source),
        );
      },
    );
  }

  Widget _buildBody(String activeId, AnimeSource source) {
    if (source.isWebView) {
      return WebSourcePage(key: ValueKey(activeId), source: source);
    }

    if (_query.length >= 2) {
      return AnimeGrid(
        key: ValueKey('search:$activeId:$_query'),
        loadPage: (page) => source.search(_query, page: page),
      );
    }

    return ListView(
      children: [
        ListTile(
          leading: const Icon(Icons.fiber_new),
          title: const Text('Seasonal'),
          subtitle: const Text('Currently airing and recent seasons'),
          onTap: () => _open(const SeasonalAnime()),
        ),
        ListTile(
          leading: const Icon(Icons.movie),
          title: const Text('Movie'),
          subtitle: const Text('Anime films'),
          onTap: () => _open(const Movie()),
        ),
        ListTile(
          leading: const Icon(Icons.label),
          title: const Text('Popular'),
          subtitle: const Text('Most watched on this source'),
          onTap: () => _open(const PopularAnime()),
        ),
        ExpansionTile(
          leading: const Icon(Icons.list),
          title: const Text('Genres'),
          children: const [GenreList()],
        ),
      ],
    );
  }
}
