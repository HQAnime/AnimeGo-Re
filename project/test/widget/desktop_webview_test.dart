import 'package:animego/core/model/VideoServer.dart';
import 'package:animego/core/native/NativeBridge.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/WatchAnimePage.dart';
import 'package:animego/ui/widget/SourcePickerButton.dart';
import 'package:animego/core/AppLocalizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.yihengquan.gogoanime');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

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
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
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

  testWidgets('embed playback keeps the browser fallback when no player opens',
      (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => 'failed');

    await tester.pumpWidget(
      MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
        home: WatchAnimePage(
          video: VideoServer.create(
            title: 'Embed',
            link: 'https://example.com/embed',
            isEmbed: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Open in browser'), findsOneWidget);
  });

  test('openWebPlayer sends the embed link, title and ad block script',
      () async {
    MethodCall? seen;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      seen = call;
      return 'ok';
    });

    final result = await NativeBridge.openWebPlayer(
      url: 'https://example.com/embed',
      title: '[03] Show',
      script: 'window.open = null;',
    );

    expect(result, 'ok');
    expect(seen?.method, 'openWebPlayer');
    expect(seen?.arguments, {
      'url': 'https://example.com/embed',
      'title': '[03] Show',
      'script': 'window.open = null;',
    });
  });

  testWidgets('embed playback opens the native desktop player', (tester) async {
    MethodCall? seen;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      seen = call;
      return 'ok';
    });

    await tester.pumpWidget(
      MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
        home: WatchAnimePage(
          video: VideoServer.create(
            title: 'Embed',
            link: 'https://example.com/embed',
            isEmbed: true,
            episodeName: '[03] Show',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(seen?.method, 'openWebPlayer');
    expect((seen!.arguments as Map)['url'], 'https://example.com/embed');
    expect((seen!.arguments as Map)['title'], '[03] Show');
    expect(find.text('Playing in the player window'), findsOneWidget);
    expect(find.text('Open in browser'), findsOneWidget);
  });

  testWidgets('missing WebView2 runtime explains how to open in browser',
      (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => 'missing');

    await tester.pumpWidget(
      MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
        home: WatchAnimePage(
          video: VideoServer.create(
            title: 'Embed',
            link: 'https://example.com/embed',
            isEmbed: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('WebView2 Runtime'), findsOneWidget);
    expect(find.text('Open in browser'), findsOneWidget);
  });
}
