import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/source/AnimeSource.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/WebSourcePage.dart';
import 'package:animego/ui/widget/AnimeGrid.dart';
import 'package:animego/ui/widget/SourcePickerButton.dart';
import 'package:material_ui/material_ui.dart';

/// Newest episodes/updates from the active source.
///
/// Content first, not source first: the source is a button in the app bar,
/// not a tab. Web-only sources embed their site here the same way the old
/// per-source tabs did.
class LatestPage extends StatelessWidget {
  const LatestPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: SourceManager.activeNotifier,
      builder: (context, activeId, _) {
        final source = SourceManager().active;
        return Scaffold(
          appBar: AppBar(
            title: Text(AppLocalizations.of(context).latest),
            actions: const [
              SourcePickerButton(),
              SizedBox(width: 8),
            ],
          ),
          body: source.isWebView
              ? WebSourcePage(key: ValueKey(activeId), source: source)
              : AnimeGrid(
                  key: ValueKey(activeId),
                  loadPage: (page) =>
                      source.browse(BrowseKind.latest, page: page),
                ),
        );
      },
    );
  }
}
