import 'package:animego/core/model/VideoServer.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/WatchAnimePage.dart';
import 'package:animego/ui/widget/SourcePickerButton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The test host has no webview_flutter implementation, which is the same
  // situation as the Windows desktop build.
  test('desktop does not restore a webview source as active', () async {
    SharedPreferences.setMockInitialValues({
      SourceManager.prefsKey: 'aniwatch',
    });

    await SourceManager().init();

    expect(SourceManager().active.isWebView, isFalse);
  });

  test('desktop ignores selecting a webview source', () async {
    SharedPreferences.setMockInitialValues({});
    await SourceManager().init();

    await SourceManager().select('miruro');

    expect(SourceManager().active.id, isNot('miruro'));
    expect(SourceManager().active.isWebView, isFalse);
  });

  testWidgets('source picker hides webview sources on desktop',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await SourceManager().init();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            actions: const [SourcePickerButton()],
          ),
        ),
      ),
    );

    await tester.tap(find.text('HiAnime'));
    await tester.pumpAndSettle();

    expect(find.text('giriGiri'), findsOneWidget);
    expect(find.text('AniWatch'), findsNothing);
    expect(find.text('Miruro'), findsNothing);
  });

  testWidgets('embed playback falls back to the browser on desktop',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: WatchAnimePage(
          video: VideoServer.create(
            title: 'Embed',
            link: 'https://example.com/embed',
            isEmbed: true,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Open in browser'), findsOneWidget);
  });
}
