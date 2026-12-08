import 'package:animego/core/model/WatchEntry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WatchEntry', () {
    test('progress is zero when the duration is unknown', () {
      final entry = WatchEntry(episodeLink: '/a', episodeName: '[1] A');

      expect(entry.progress, 0.0);
    });

    test('progress divides position by duration', () {
      final entry = WatchEntry(
        episodeLink: '/a',
        episodeName: '[1] A',
        positionSec: 60,
        durationSec: 240,
      );

      expect(entry.progress, 0.25);
    });

    test('survives a json round trip', () {
      final entry = WatchEntry(
        episodeLink: '/a',
        episodeName: '[1] A',
        animeName: 'A',
        positionSec: 30,
        durationSec: 120,
        done: true,
      );

      final copy = WatchEntry.fromJson(entry.toJson());

      expect(copy.episodeLink, entry.episodeLink);
      expect(copy.positionSec, 30);
      expect(copy.durationSec, 120);
      expect(copy.done, isTrue);
    });

    test('falls back when the saved json has no timestamp', () {
      final copy = WatchEntry.fromJson({
        'episodeLink': '/a',
        'episodeName': '[1] A',
      });

      expect(copy.updatedAt, isNotNull);
      expect(copy.done, isFalse);
    });
  });

  group('animeTitle', () {
    test('strips a leading bracketed number', () {
      expect(WatchEntry.animeTitle('[12] Naruto'), 'Naruto');
    });

    test('strips a trailing episode marker', () {
      expect(WatchEntry.animeTitle('One Piece 第105話'), 'One Piece');
    });

    test('returns null when nothing is left', () {
      expect(WatchEntry.animeTitle('[3]'), isNull);
    });
  });

  group('groupWatchHistory', () {
    test('keeps episodes of the same show together', () {
      final groups = groupWatchHistory([
        WatchEntry(episodeLink: '/b2', episodeName: '[2] B'),
        WatchEntry(episodeLink: '/a1', episodeName: '[1] A'),
        WatchEntry(episodeLink: '/b3', episodeName: '[3] B'),
      ]);

      expect(groups.length, 2);
      expect(groups.first.title, 'B');
      expect(groups.first.entries.length, 2);
    });

    test('groups are ordered by the newest entry', () {
      final groups = groupWatchHistory([
        WatchEntry(episodeLink: '/b', episodeName: '[1] B'),
        WatchEntry(episodeLink: '/a', episodeName: '[1] A'),
      ]);

      expect(groups.map((g) => g.title), ['B', 'A']);
    });

    test('falls back to the link when the title is only a number', () {
      final groups = groupWatchHistory([
        WatchEntry(episodeLink: '/show-1', episodeName: '[1]'),
        WatchEntry(episodeLink: '/show-2', episodeName: '[1]'),
      ]);

      expect(groups.length, 2);
    });
  });
}