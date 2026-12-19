import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/source/AnimeSource.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/shell/ShellComponents.dart';
import 'package:animego/ui/shell/windows/FluentComponents.dart';
import 'package:animego/ui/shell/windows/latest_page.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../source/fake_source.dart';

/// A second streaming source, so the picker has something to switch to.
class _OtherSource extends FakeSource {
  @override
  String get id => 'other';

  @override
  String get name => 'Other Source';
}

/// Torrent sources must stay out of the picker.
class _TorrentSource extends FakeSource {
  @override
  String get id => 'torrent';

  @override
  String get name => 'Torrent Source';

  @override
  SourceKind get kind => SourceKind.torrent;
}

Future<void> _pumpLatest(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  await SourceManager().init();
  SourceManager().register(FakeSource());
  SourceManager().register(_OtherSource());
  SourceManager().register(_TorrentSource());
  await SourceManager().select('fake');
  tester.view.physicalSize = const Size(1200, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    // The test platform isn't Windows, so the page gets its Fluent
    // components the way a shell override would provide them.
    ShellComponentsProvider(
      components: fluentShellComponents,
      child: FluentApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const WindowsLatestPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('header shows the page title and the active source',
      (tester) async {
    await _pumpLatest(tester);

    expect(find.text('Latest'), findsOneWidget);
    expect(find.text('Fake Source'), findsOneWidget);
    // The fake source returns no anime, so the grid sits in its empty state.
    expect(find.textContaining('Nothing was found'), findsOneWidget);
  });

  testWidgets('the picker switches the active source', (tester) async {
    await _pumpLatest(tester);

    await tester.tap(find.byType(DropDownButton));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Other Source').hitTestable());
    await tester.pumpAndSettle();

    // The header follows the active source once the flyout is gone.
    expect(find.text('Other Source'), findsOneWidget);
    expect(find.text('Fake Source'), findsNothing);
  });

  testWidgets('torrent sources stay out of the picker', (tester) async {
    await _pumpLatest(tester);

    await tester.tap(find.byType(DropDownButton));
    await tester.pumpAndSettle();

    expect(find.text('Fake Source').hitTestable(), findsOneWidget);
    expect(find.text('Other Source').hitTestable(), findsOneWidget);
    expect(find.text('Torrent Source'), findsNothing);
  });
}