import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/Util.dart';
import 'package:animego/core/source/AnimeSource.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/widget/AnimeGrid.dart';
import 'package:fluent_ui/fluent_ui.dart';

/// Latest page for the Windows shell.
///
/// Windows has no webview, so SourceManager never registers a web-only
/// source here: only native sources reach the grid below. The chrome is
/// Fluent, a page header with the source picker on the right.
class WindowsLatestPage extends StatelessWidget {
  const WindowsLatestPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: SourceManager.activeNotifier,
      builder: (context, activeId, _) {
        final source = SourceManager().active;
        return ScaffoldPage(
          header: PageHeader(
            title: Text(AppLocalizations.of(context).latest),
            commandBar: const _SourcePicker(),
          ),
          content: AnimeGrid(
            key: ValueKey(activeId),
            loadPage: (page) =>
                source.browse(BrowseKind.latest, page: page),
          ),
        );
      },
    );
  }
}

/// Drop-down that shows the active streaming source and lets you switch.
///
/// Torrent sources are left out on purpose, same as the Material picker:
/// they live behind their own page and should not replace the source the
/// rest of the app uses.
class _SourcePicker extends StatelessWidget {
  const _SourcePicker();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: SourceManager.activeNotifier,
      builder: (context, _, __) {
        final manager = SourceManager();
        final active = manager.active;
        final choices = manager.sources
            .where((s) =>
                s.kind != SourceKind.torrent &&
                (!s.isWebView || Util.supportsWebView()))
            .toList(growable: false);

        return DropDownButton(
          title: Text(active.name),
          items: choices
              .map(
                (source) => MenuFlyoutItem(
                  text: Text(source.name),
                  selected: source.id == active.id,
                  onPressed: () => manager.select(source.id),
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }
}