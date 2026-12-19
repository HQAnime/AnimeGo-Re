import 'dart:convert';

import 'package:animego/core/AppLanguage.dart';
import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/model/BasicAnime.dart';
import 'package:animego/core/model/FavouriteAnime.dart';
import 'package:animego/core/model/GithubUpdate.dart';
import 'package:animego/core/model/WatchEntry.dart';
import 'package:animego/core/parser/UpdateParser.dart';
import 'package:animego/ui/widget/AnimeFlatButton.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// It handles global data
class Global {
  // Constants
  static final appVersion = '1.4.0';
  static final github = 'https://github.com/HQAnime/AnimeGo-Re';
  static final latestRelease =
      'https://github.com/HQAnime/AnimeGo-Re/releases/latest';
  static final email =
      'mailto:development.henryquan@gmail.com?subject=[AnimeGo $appVersion] ';

  /// Whether the app has been init
  bool _hasInit = false;

  /// Relating to app update
  bool _hasChecked = false;
  late DateTime _lastDate;
  late GithubUpdate _update;

  /// Whwther dub anime should be hidden
  bool? _hideDUB;
  bool? get hideDUB => _hideDUB;
  set hideDUB(bool? value) {
    this._hideDUB = value;
    prefs.setBool(hideDubAnime, _hideDUB ?? false);
  }

  /// Whether Android should ask built-in player vs other apps before playing.
  /// Off by default so a tap plays immediately in the native player.
  bool _askPlayerChoice = false;
  bool get askPlayerChoice => _askPlayerChoice;
  set askPlayerChoice(bool value) {
    _askPlayerChoice = value;
    prefs.setBool(askPlayerChoiceKey, value);
  }

  /// Text size multiplier. Pages read this back through [MediaQuery] and reflow
  /// their grids around it, so big text gives fewer larger cards instead of
  /// clipped ones.
  static const minFontScale = 0.8;
  static const maxFontScale = 2.5;

  double _fontScale = 1.0;
  double get fontScale => _fontScale;

  /// Notified so the app rebuilds when the slider moves in settings.
  static final ValueNotifier<double> fontScaleNotifier =
      ValueNotifier(1.0);

  set fontScale(double value) {
    _fontScale = value.clamp(minFontScale, maxFontScale);
    prefs.setDouble(fontScaleKey, _fontScale);
    fontScaleNotifier.value = _fontScale;
  }

  /// Null means follow the system theme. True forces dark regardless.
  bool? _forceDark;
  bool? get forceDark => _forceDark;

  static final ValueNotifier<bool?> forceDarkNotifier = ValueNotifier(null);

  set forceDark(bool? value) {
    _forceDark = value;
    if (value == null) {
      prefs.remove(forceDarkKey);
    } else {
      prefs.setBool(forceDarkKey, value);
    }
    forceDarkNotifier.value = value;
  }

  /// App language. [AppLanguage.system] follows the device language.
  AppLanguage _language = AppLanguage.system;
  AppLanguage get language => _language;

  static final ValueNotifier<AppLanguage> languageNotifier =
      ValueNotifier(AppLanguage.system);

  set language(AppLanguage value) {
    _language = value;
    final code = value.code;
    if (code == null) {
      prefs.remove(languageKey);
    } else {
      prefs.setString(languageKey, code);
    }
    languageNotifier.value = value;
  }

  /// History list, most recent first.
  List<WatchEntry> _history = [];

  /// Fired when history changes so the history page can rebuild without being
  /// reopened. The player writes from a different route than the page reads.
  static final ValueNotifier<int> historyNotifier = ValueNotifier(0);

  List<WatchEntry> get historyList => List.unmodifiable(_history);

  bool hasWatched(String? episodeLink) {
    if (episodeLink == null) return false;
    return _history.any((e) => e.episodeLink == episodeLink);
  }

  WatchEntry? watchEntryFor(String? episodeLink) {
    if (episodeLink == null) return null;
    final idx = _history.indexWhere((e) => e.episodeLink == episodeLink);
    return idx >= 0 ? _history[idx] : null;
  }

  void clearHistory() {
    _history = [];
    prefs.remove(watchHistory);
    historyNotifier.value++;
  }

  /// Record progress for one episode. Re-saving the same episode replaces the
  /// old entry instead of adding a second row for it.
  void saveWatchEntry(WatchEntry entry) {
    final idx = _history.indexWhere((e) => e.episodeLink == entry.episodeLink);
    if (idx >= 0) {
      _history[idx] = entry;
    } else {
      _history.insert(0, entry);
    }
    prefs.setString(watchHistory, jsonEncode(_encodeHistory()));
    historyNotifier.value++;
  }

  List<Map<String, dynamic>> _encodeHistory() =>
      _history.map((e) => e.toJson()).toList(growable: false);

  /// Reads the saved history. Older builds stored a wrapped list of name and
  /// link only, so those entries come back with no position rather than being
  /// dropped or crashing the app on launch.
  @visibleForTesting
  List<WatchEntry> decodeHistory(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];

      final entries = <WatchEntry>[];
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        // Old rows have no episodeLink key. Treat the link as the identity so
        // a resume still works even though we never recorded a position.
        final link = item['episodeLink'] ?? item['link'];
        if (link is! String || link.isEmpty) continue;
        entries.add(WatchEntry.fromJson({
          ...item,
          'episodeLink': link,
          'episodeName': item['episodeName'] ?? item['name'] ?? '',
        }));
      }
      return entries;
    } catch (e) {
      print('Failed to read watch history: $e');
      return [];
    }
  }

  /// Favourite list
  FavouriteAnime _favourite = FavouriteAnime();
  List<BasicAnime?> get favouriteList => _favourite.list;
  bool isFavourite(BasicAnime? anime) => _favourite.contains(anime);
  void removeFromFavourite(BasicAnime? anime) {
    _favourite.remove(anime);
    prefs.setString(favouriteAnime, jsonEncode(_favourite.toJson()));
  }

  void addToFavourite(BasicAnime? anime) {
    _favourite.add(anime);
    // Save
    prefs.setString(favouriteAnime, jsonEncode(_favourite.toJson()));
  }

  // Relating to local data
  late SharedPreferences prefs;
  final watchHistory = 'AnimeGo:WatchHistory';
  final favouriteAnime = 'AnimeGo:FavouriteAnime';
  final hideDubAnime = 'AnimeGo:HideDUB';
  final askPlayerChoiceKey = 'AnimeGo:AskPlayerChoice';
  final lastUpdateDate = 'AnimeGo:LastUpdateDate';
  final fontScaleKey = 'AnimeGo:FontScale';
  final forceDarkKey = 'AnimeGo:ForceDark';
  final languageKey = 'AnimeGo:Language';

  // Singleton pattern
  Global._init();
  static final Global _instance = Global._init();

  // Use dart's factory constructor to implement this patternx
  factory Global() {
    return _instance;
  }

  Future<bool> init() async {
    // This method can be called multiple times, only init if hasn't
    if (!_hasInit) {
      // Setup shared preference
      prefs = await SharedPreferences.getInstance();

      // Check if it needs to check for update
      String? dateString = prefs.getString(lastUpdateDate);
      if (dateString == null) {
        dateString = DateTime.now().toString();
        prefs.setString(lastUpdateDate, dateString);
      }
      this._lastDate = DateTime.parse(dateString);

      // Load history and favourite anime
      String? historyString = prefs.getString(watchHistory);
      if (historyString != null) {
        this._history = decodeHistory(historyString);
      }

      String? favouriteString = prefs.getString(favouriteAnime);
      if (favouriteString != null) {
        this._favourite = FavouriteAnime.fromJson(jsonDecode(favouriteString));
      }

      // Set to false by default
      this._hideDUB = prefs.getBool(hideDubAnime) ?? false;
      this._askPlayerChoice = prefs.getBool(askPlayerChoiceKey) ?? false;

      // Appearance. Both stay at their defaults when nothing was saved.
      this._fontScale = prefs.getDouble(fontScaleKey) ?? 1.0;
      fontScaleNotifier.value = _fontScale;
      this._forceDark = prefs.getBool(forceDarkKey);
      forceDarkNotifier.value = _forceDark;
      this._language = AppLanguage.fromCode(prefs.getString(languageKey));
      languageNotifier.value = _language;

      // Set the flag to true
      _hasInit = true;
    }

    return true;
  }

  /// Check for update from github
  Future<void> checkForUpdate(BuildContext context,
      {bool force = false}) async {
    // Check if the difference is at least 30 days
    if (!force && _lastDate.difference(DateTime.now()).inDays < 15) {
      print('No need to check for update');
      return;
    }

    // Only check if not checked yet
    if (!_hasChecked) {
      _hasChecked = true;
      final parser = UpdateParser();
      this._update = parser.parseHTML(
        await parser.downloadHTML(),
      );
    }

    if (_update.version != appVersion) {
      print('There is an update');
      // Update the date
      prefs.setString(lastUpdateDate, _lastDate.toString());
      // The context may be gone if the async download took a while.
      if (!context.mounted) return;
      // Show update dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (c) {
          final l10n = AppLocalizations.of(c);
          return AlertDialog(
            title: Text(l10n.versionTitle(_update.version ?? '??')),
            content:
                Text(_update.newFeatures ?? l10n.updateContentFallback),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.close),
              ),
              TextButton(
                onPressed: () => launchUrlString(_update.downloadLink ??
                    'https://github.com/HQAnime/AnimeGo-Re/releases/latest'),
                child: Text(l10n.updateNowAndroid),
              ),
            ],
          );
        },
      );
    } else {
      print('Up to date');
      // Only show this in force mode
      if (force) {
        if (!context.mounted) return;
        showDialog(
          context: context,
          builder: (c) {
            final l10n = AppLocalizations.of(c);
            return AlertDialog(
              title: Text(l10n.updateUpToDate),
              content: Text(l10n.usingLatestVersion),
              actions: [
                AnimeFlatButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.close),
                ),
              ],
            );
          },
        );
      }
    }
  }
}
