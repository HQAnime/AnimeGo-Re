import 'package:animego/core/AppLanguage.dart';
import 'package:animego/core/Global.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('saved language loads and changes are saved', () async {
    SharedPreferences.setMockInitialValues({'AnimeGo:Language': 'zh'});
    await Global().init();

    expect(Global().language, AppLanguage.chinese);
    expect(Global.languageNotifier.value, AppLanguage.chinese);

    Global().language = AppLanguage.japanese;
    expect(Global.languageNotifier.value, AppLanguage.japanese);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('AnimeGo:Language'), 'ja');

    Global().language = AppLanguage.system;
    expect(Global.languageNotifier.value, AppLanguage.system);
    expect(prefs.getString('AnimeGo:Language'), isNull);
  });
}
