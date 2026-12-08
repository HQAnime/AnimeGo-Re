import 'package:animego/core/Global.dart';
import 'package:animego/core/model/WatchEntry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Global is a singleton and init() only loads once, so the first test seeds
  // prefs and calls init. The rest write through saveWatchEntry and check the
  // in memory list, which is what the app actually reads.
  test('reads history saved by the new format', () async {
    SharedPreferences.setMockInitialValues({
      'AnimeGo:WatchHistory':
          '[{"episodeLink":"/a","episodeName":"[1] A",'
          '"positionSec":60,"durationSec":240,"done":false,'
          '"updatedAt":"2026-01-02T03:04:05.000"}]',
    });

    await Global().init();

    final history = Global().historyList;
    expect(history.length, 1);
    expect(history.first.episodeName, '[1] A');
    expect(history.first.positionSec, 60);
    expect(history.first.progress, 0.25);
  });

  test('saving the same episode twice replaces the row', () {
    final global = Global();

    global.saveWatchEntry(WatchEntry(
      episodeLink: '/dup',
      episodeName: '[1] A',
      positionSec: 10,
    ));
    global.saveWatchEntry(WatchEntry(
      episodeLink: '/dup',
      episodeName: '[1] A',
      positionSec: 90,
    ));

    final matches =
        global.historyList.where((e) => e.episodeLink == '/dup').toList();
    expect(matches.length, 1);
    expect(matches.first.positionSec, 90);
  });

  test('new entries go to the front', () {
    final global = Global();

    global.saveWatchEntry(
      WatchEntry(episodeLink: '/first', episodeName: '[1] A'),
    );
    global.saveWatchEntry(
      WatchEntry(episodeLink: '/second', episodeName: '[2] B'),
    );

    expect(global.historyList.first.episodeLink, '/second');
  });

  test('hasWatched matches on the episode link', () {
    final global = Global();
    global.saveWatchEntry(
      WatchEntry(episodeLink: '/watched', episodeName: '[1] A'),
    );

    expect(global.hasWatched('/watched'), isTrue);
    expect(global.hasWatched('/never'), isFalse);
    expect(global.hasWatched(null), isFalse);
  });

  test('watchEntryFor returns the saved progress', () {
    final global = Global();
    global.saveWatchEntry(WatchEntry(
      episodeLink: '/resume',
      episodeName: '[1] A',
      positionSec: 42,
      durationSec: 100,
    ));

    expect(global.watchEntryFor('/resume')?.positionSec, 42);
    expect(global.watchEntryFor('/missing'), isNull);
  });

  test('clearHistory empties the list and bumps the notifier', () {
    final global = Global();
    var fired = 0;
    void listener() => fired++;
    Global.historyNotifier.addListener(listener);
    addTearDown(() => Global.historyNotifier.removeListener(listener));

    global.saveWatchEntry(
      WatchEntry(episodeLink: '/clear', episodeName: '[1] A'),
    );
    final before = fired;

    global.clearHistory();

    expect(global.historyList, isEmpty);
    expect(fired, greaterThan(before));
  });
}