import 'dart:async';

import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/model/AnimeInfo.dart';
import 'package:animego/core/source/AnimeSource.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/core/source/bangumi/BangumiService.dart';
import 'package:animego/ui/page/Movie.dart';
import 'package:animego/ui/page/PopularAnime.dart';
import 'package:animego/ui/page/SeasonalAnime.dart';
import 'package:animego/ui/page/WebSourcePage.dart';
import 'package:animego/ui/widget/AnimeGrid.dart';
import 'package:animego/ui/widget/GenreList.dart';
import 'package:animego/ui/widget/SourcePickerButton.dart';
import 'package:material_ui/material_ui.dart';

/// Search and browse past anime on the active source.
///
/// A filled search box sits at the top so it reads as the main thing to tap.
/// Before a query there are browse shortcuts for seasonal, movies, popular,
/// genres and the torrent list.
class ListPage extends StatefulWidget {
  const ListPage({Key? key, this.bangumi}) : super(key: key);

  /// Injectable for widget tests; defaults to the shared Bangumi client.
  final BangumiService? bangumi;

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

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    if (_query.isNotEmpty) setState(() => _query = '');
  }

  /// Search active source, retrying with the Bangumi Chinese title when a
  /// Chinese source misses an English/romaji query.
  Future<List<AnimeInfo>> _search(AnimeSource source, int page) async {
    final results = await source.search(_query, page: page);
    if (page == 1 && results.isEmpty && source.prefersNativeTitles) {
      final bangumi = widget.bangumi ?? BangumiService.instance;
      final cn = await bangumi.chineseTitle(_query);
      if (cn != null && cn != _query) {
        return source.search(cn, page: page);
      }
    }
    return results;
  }

  void _open(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: SourceManager.activeNotifier,
      builder: (context, activeId, _) {
        final l10n = AppLocalizations.of(context);
        final source = SourceManager().active;
        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.search),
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

  Widget _buildSearchBox() {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: TextField(
        key: const Key('list-search'),
        controller: _controller,
        autocorrect: false,
        textInputAction: TextInputAction.search,
        style: Theme.of(context).textTheme.bodyLarge,
        decoration: InputDecoration(
          hintText: l10n.searchPastAnime,
          hintStyle: TextStyle(color: scheme.onSurfaceVariant),
          prefixIcon: Icon(Icons.search, color: scheme.onSurfaceVariant),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: l10n.clearSearch,
                    icon: const Icon(Icons.clear),
                    onPressed: _clear,
                  ),
          ),
          filled: true,
          fillColor: scheme.surfaceContainerHighest,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide(color: scheme.primary, width: 2),
          ),
        ),
        onChanged: _onChanged,
        onSubmitted: _submit,
      ),
    );
  }

  Widget _buildBody(String activeId, AnimeSource source) {
    if (source.isWebView) {
      return WebSourcePage(key: ValueKey(activeId), source: source);
    }

    if (_query.length >= 2) {
      return Column(
        children: [
          _buildSearchBox(),
          Expanded(
            child: AnimeGrid(
              key: ValueKey('search:$activeId:$_query'),
              loadPage: (page) => _search(source, page),
            ),
          ),
        ],
      );
    }

    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        _buildSearchBox(),
        Expanded(
          child: ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.fiber_new),
                title: Text(l10n.seasonal),
                subtitle: Text(l10n.seasonalSubtitle),
                onTap: () => _open(const SeasonalAnime()),
              ),
              ListTile(
                leading: const Icon(Icons.movie),
                title: Text(l10n.movie),
                subtitle: Text(l10n.movieSubtitle),
                onTap: () => _open(const Movie()),
              ),
              ListTile(
                leading: const Icon(Icons.label),
                title: Text(l10n.popular),
                subtitle: Text(l10n.popularSubtitle),
                onTap: () => _open(const PopularAnime()),
              ),
              ExpansionTile(
                leading: const Icon(Icons.list),
                title: Text(l10n.genres),
                children: const [GenreList()],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
