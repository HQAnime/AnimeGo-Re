import 'package:animego/core/AppLanguage.dart';
import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/Global.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/main.dart';
import 'package:animego/ui/page/Settings.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../source/fake_source.dart';

Future<void> _useFakeSource() async {
  SharedPreferences.setMockInitialValues({});
  await Global().init();
  Global().language = AppLanguage.system;
  await SourceManager().init();
  SourceManager().register(FakeSource());
  await SourceManager().select('fake');
}

void _setPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _localizedApp(Widget home) {
  return ValueListenableBuilder<AppLanguage>(
    valueListenable: Global.languageNotifier,
    builder: (context, language, _) => MaterialApp(
      locale: language.locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('home follows the device language by default', (tester) async {
    await _useFakeSource();
    _setPhone(tester);
    tester.binding.platformDispatcher.localesTestValue = const [
      Locale('ja', 'JP'),
    ];
    addTearDown(
      tester.binding.platformDispatcher.clearLocalesTestValue,
    );

    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    final bar = find.byType(NavigationBar);
    for (final label in ['最新', 'スケジュール', '検索', '履歴', 'その他']) {
      expect(
        find.descendant(of: bar, matching: find.text(label)),
        findsOneWidget,
        reason: '$label should be a Japanese destination',
      );
    }

    Global().language = AppLanguage.chinese;
    await tester.pumpAndSettle();
    for (final label in ['最新', '时间表', '搜索', '历史', '更多']) {
      expect(
        find.descendant(of: bar, matching: find.text(label)),
        findsOneWidget,
        reason: '$label should be a Chinese destination',
      );
    }
  });

  testWidgets('language dropdown changes the app language', (tester) async {
    await _useFakeSource();
    _setPhone(tester);
    Global().language = AppLanguage.chinese;

    await tester.pumpWidget(_localizedApp(const Settings()));
    await tester.pumpAndSettle();

    expect(find.text('设置'), findsOneWidget);
    expect(find.text('语言'), findsOneWidget);
    final dropdown = find.byType(DropdownButton<AppLanguage>);
    expect(
      tester.widget<DropdownButton<AppLanguage>>(dropdown).value,
      AppLanguage.chinese,
    );

    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    expect(find.text('跟随系统'), findsOneWidget);
    await tester.tap(find.text('日本語').last);
    await tester.pumpAndSettle();

    expect(Global().language, AppLanguage.japanese);
    expect(find.text('設定'), findsOneWidget);
    expect(find.text('言語'), findsOneWidget);
    expect(
      tester.widget<DropdownButton<AppLanguage>>(dropdown).value,
      AppLanguage.japanese,
    );
  });
}
