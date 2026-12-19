import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/widget/AnimeGrid.dart';
import 'package:material_ui/material_ui.dart';

/// SearchAnime class
class SearchAnime extends StatefulWidget {
  const SearchAnime({
    Key? key,
    this.initialQuery,
  }) : super(key: key);

  /// Pre-fills the box and runs the search straight away. Used when the
  /// schedule cannot match a title on the active source by itself.
  final String? initialQuery;

  @override
  _SearchAnimeState createState() => _SearchAnimeState();
}

class _SearchAnimeState extends State<SearchAnime> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialQuery ?? '');
  String search = '';
  String formattedSearch = '';

  @override
  void initState() {
    super.initState();
    final query = widget.initialQuery?.trim() ?? '';
    if (query.isNotEmpty) {
      search = query;
      formattedSearch = query.split(' ').join('%20');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          style: const TextStyle(fontSize: 20),
          decoration: InputDecoration.collapsed(
            hintText: AppLocalizations.of(context).searchAnime,
            hintStyle: TextStyle(
              fontSize: 20,
              color: Theme.of(context).hintColor,
            ),
          ),
          autocorrect: false,
          autofocus: widget.initialQuery == null,
          onChanged: (t) {
            setState(() {
              this.search = t;
              this.formattedSearch = '';
            });
          },
          onSubmitted: (t) {
            setState(() {
              this.search = t;
              // Replace space with %20
              this.formattedSearch = t.split(' ').join('%20');
            });
          },
          onEditingComplete: () {
            FocusScope.of(context).requestFocus(FocusNode());
            setState(() {
              this.formattedSearch = search.split(' ').join('%20');
            });
          },
        ),
      ),
      body: renderGrid(),
    );
  }

  Widget renderGrid() {
    if (formattedSearch.length < 3) {
      return Container();
    } else {
      return ValueListenableBuilder<String>(
        valueListenable: SourceManager.activeNotifier,
        builder: (context, activeId, child) {
          final source = SourceManager().active;
          return AnimeGrid(
            key: ValueKey(activeId),
            loadPage: (page) => source.search(this.search, page: page),
          );
        },
      );
    }
  }
}
