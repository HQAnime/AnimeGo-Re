import 'package:animego/core/model/AiringEntry.dart';
import 'package:flutter_test/flutter_test.dart';

/// Unix seconds for a local wall-clock time, so the weekday is the same on
/// every machine the test runs on.
int _at(int year, int month, int day, int hour) =>
    DateTime(year, month, day, hour).millisecondsSinceEpoch ~/ 1000;

Map<String, dynamic> _row({
  String? english,
  String? romaji,
  String? native,
  int? airingAt,
  int? episode = 1,
  int id = 10,
}) =>
    {
      'airingAt': airingAt ?? _at(2026, 12, 7, 12),
      'episode': episode,
      'media': {
        'id': id,
        'title': {
          if (english != null) 'english': english,
          if (romaji != null) 'romaji': romaji,
          if (native != null) 'native': native,
        },
        'coverImage': {'large': 'https://x/c.jpg'},
      },
    };

void main() {
  group('AiringEntry.fromAniList', () {
    test('prefers the english title', () {
      final entry = AiringEntry.fromAniList(_row(
        english: 'Frieren: Beyond Journey\'s End',
        romaji: 'Sousou no Frieren',
        native: '葬送のフリーレン',
      ));

      expect(entry.title, 'Frieren: Beyond Journey\'s End');
      expect(entry.mediaId, 10);
      expect(entry.cover, 'https://x/c.jpg');
      expect(entry.episode, 1);
    });

    test('falls back to romaji, then native', () {
      expect(AiringEntry.fromAniList(_row(romaji: 'R')).title, 'R');
      expect(AiringEntry.fromAniList(_row(native: 'N')).title, 'N');
      expect(AiringEntry.fromAniList({'media': {}}).title, 'Unknown');
    });

    test('search titles are ordered and deduped', () {
      final entry = AiringEntry.fromAniList(_row(
        english: 'One Piece',
        romaji: 'One Piece',
        native: 'ワンピース',
      ));

      expect(entry.searchTitles, ['One Piece', 'ワンピース']);
    });
  });

  group('AiringEntry.groupByWeekday', () {
    // Monday 2026-12-07 is day 0, Sunday 2026-12-13 is day 6.
    test('puts each entry under its local weekday', () {
      final entries = [
        AiringEntry.fromAniList(_row(english: 'Wed', airingAt: _at(2026, 12, 9, 8))),
        AiringEntry.fromAniList(_row(english: 'Mon', airingAt: _at(2026, 12, 7, 8))),
        AiringEntry.fromAniList(_row(english: 'Sun', airingAt: _at(2026, 12, 13, 8))),
      ];

      final days = AiringEntry.groupByWeekday(entries);

      expect(days.length, 7);
      expect(days[0].map((e) => e.title), ['Mon']);
      expect(days[2].map((e) => e.title), ['Wed']);
      expect(days[6].map((e) => e.title), ['Sun']);
    });

    test('sorts each day by air time', () {
      final entries = [
        AiringEntry.fromAniList(_row(english: 'Late', airingAt: _at(2026, 12, 7, 22))),
        AiringEntry.fromAniList(_row(english: 'Early', airingAt: _at(2026, 12, 7, 1))),
      ];

      final days = AiringEntry.groupByWeekday(entries);

      expect(days[0].map((e) => e.title), ['Early', 'Late']);
    });
  });

  test('survives a json round trip', () {
    final entry = AiringEntry.fromAniList(_row(
      english: 'One Piece',
      romaji: 'One Piece',
      native: 'ワンピース',
      episode: 1100,
    ));

    final copy = AiringEntry.fromJson(entry.toJson());

    expect(copy.mediaId, entry.mediaId);
    expect(copy.title, 'One Piece');
    expect(copy.romaji, 'One Piece');
    expect(copy.native, 'ワンピース');
    expect(copy.cover, 'https://x/c.jpg');
    expect(copy.airingAt, entry.airingAt);
    expect(copy.episode, 1100);
  });
}
