import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/Util.dart';
import 'package:animego/core/source/AnimeSource.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:material_ui/material_ui.dart';

/// App bar button that shows the active streaming source and lets you switch.
///
/// Torrent sources (Nyaa) are left out on purpose: they live behind their own
/// page and should not replace the source the rest of the app uses.
class SourcePickerButton extends StatelessWidget {
  const SourcePickerButton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: SourceManager.activeNotifier,
      builder: (context, activeId, _) {
        final manager = SourceManager();
        final active = manager.active;
        final choices = manager.sources
            .where((s) =>
                s.kind != SourceKind.torrent &&
                (!s.isWebView || Util.supportsWebView()))
            .toList(growable: false);

        return PopupMenuButton<String>(
          tooltip: AppLocalizations.of(context).switchSource,
          initialValue: active.id,
          onSelected: (id) => manager.select(id),
          itemBuilder: (context) => choices
              .map(
                (source) => PopupMenuItem<String>(
                  value: source.id,
                  child: Row(
                    children: [
                      Icon(
                        source.isWebView
                            ? Icons.language_outlined
                            : Icons.play_circle_outline,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(source.name)),
                      if (source.id == active.id)
                        const Icon(Icons.check, size: 18),
                    ],
                  ),
                ),
              )
              .toList(growable: false),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.swap_horiz, size: 20),
                const SizedBox(width: 6),
                Text(active.name),
                const Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
        );
      },
    );
  }
}
