import 'package:animego/core/AppLocalizations.dart';
import 'package:material_ui/material_ui.dart';

/// App language chosen in settings. [system] follows the device language.
enum AppLanguage {
  system(null),
  english('en'),
  chinese('zh'),
  japanese('ja');

  const AppLanguage(this.code);

  final String? code;

  Locale? get locale => code == null ? null : Locale(code!);

  static AppLanguage fromCode(String? code) {
    for (final language in values) {
      if (language.code == code) return language;
    }
    return AppLanguage.system;
  }
}

extension AppLanguageLabel on AppLocalizations {
  String languageName(AppLanguage language) {
    switch (language) {
      case AppLanguage.system:
        return systemDefault;
      case AppLanguage.english:
        return 'English';
      case AppLanguage.chinese:
        return '中文';
      case AppLanguage.japanese:
        return '日本語';
    }
  }
}
