import 'package:animego/core/Global.dart';
import 'package:flutter_test/flutter_test.dart';

/// The stored history format has changed, so the decode path is the part that
/// can lose someone's list on upgrade. These call it directly rather than
/// through init(), because Global is a singleton and only loads once.
void main() {
  final global = Global();

  test('ignores junk without throwing', () {
    // Reaching this line at all means startup survived the bad value.
    expect(global.decodeHistory('not json'), isEmpty);
  });

  test('drops rows that have no link', () {
    final history = global.decodeHistory(
      '[{"name":"broken"},{"episodeLink":"/a","episodeName":"A"}]',
    );

    expect(history.length, 1);
    expect(history.first.episodeLink, '/a');
  });

  test('keeps an old name and link row as a resume point', () {
    final history = global.decodeHistory('[{"name":"[1] A","link":"/a"}]');

    expect(history.length, 1);
    expect(history.first.episodeLink, '/a');
    expect(history.first.episodeName, '[1] A');
    // No position was ever recorded, so the row shows as unwatched progress.
    expect(history.first.positionSec, 0);
  });

  test('old wrapped format is ignored rather than crashing', () {
    final history = global.decodeHistory('{"history":[{"name":"A","link":"/a"}]}');

    expect(history, isEmpty);
  });

  test('reads a saved entry with its position', () {
    final history = global.decodeHistory(
      '[{"episodeLink":"/a","episodeName":"[1] A",'
      '"positionSec":60,"durationSec":240,"done":false,'
      '"updatedAt":"2026-01-02T03:04:05.000"}]',
    );

    expect(history.length, 1);
    expect(history.first.progress, 0.25);
  });
}
