import 'dart:convert';

import 'package:animego/core/model/CanonicalInfo.dart';
import 'package:animego/core/source/anilist/AniListService.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One airingSchedules page as AniList returns it.
String _schedulePage({
  required int airingAt,
  required bool hasNext,
  String title = 'One Piece',
}) {
  return jsonEncode({
    'data': {
      'Page': {
        'pageInfo': {'hasNextPage': hasNext},
        'airingSchedules': [
          {
            'airingAt': airingAt,
            'episode': 1100,
            'media': {
              'id': 21,
              'title': {
                'romaji': title,
                'english': title,
                'native': title,
              },
              'coverImage': {'large': 'c.jpg'},
            },
          }
        ],
      }
    }
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CanonicalInfo.fromAniList', () {
    test('maps the media payload', () {
      final info = CanonicalInfo.fromAniList({
        'id': 21,
        'idMal': 21,
        'title': {'romaji': 'ONE PIECE', 'english': 'One Piece'},
        'coverImage': {'large': 'https://x/c.jpg'},
        'description': 'Pirates',
        'episodes': null,
        'status': 'RELEASING',
        'genres': ['Action', 'Adventure'],
      });

      expect(info.anilistId, 21);
      expect(info.malId, 21);
      expect(info.title, 'One Piece');
      expect(info.coverImage, 'https://x/c.jpg');
      expect(info.episodes, isNull);
      expect(info.genres, ['Action', 'Adventure']);
    });

    test('falls back to romaji when there is no english title', () {
      final info = CanonicalInfo.fromAniList({
        'id': 1,
        'title': {'romaji': 'Kimetsu no Yaiba'},
        'genres': [],
      });

      expect(info.title, 'Kimetsu no Yaiba');
      expect(info.malId, isNull);
      expect(info.genres, isEmpty);
    });
  });

  group('AniListService', () {
    test('parses a search response and caches it', () async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect((body['variables'] as Map)['search'], 'naruto');
        return http.Response(
          jsonEncode({
            'data': {
              'Media': {
                'id': 20,
                'idMal': 20,
                'title': {'romaji': 'NARUTO', 'english': 'Naruto'},
                'coverImage': {'large': 'c.jpg'},
                'description': 'ninja',
                'episodes': 220,
                'status': 'FINISHED',
                'genres': ['Action'],
              }
            }
          }),
          200,
        );
      });

      final service = AniListService(client: client);
      final first = await service.search('naruto');
      final second = await service.search('naruto');

      expect(first?.anilistId, 20);
      expect(second?.malId, 20);
      expect(calls, 1);
    });

    test('returns null on a non-200 response', () async {
      final service = AniListService(
        client: MockClient((_) async => http.Response('nope', 500)),
      );

      expect(await service.search('x'), isNull);
    });
  });

  group('AniListService.scheduleWeek', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('pages through the week and stops when there is no next page',
        () async {
      var calls = 0;
      final airingAt =
          DateTime(2026, 12, 9, 12).millisecondsSinceEpoch ~/ 1000;
      final service = AniListService(
        client: MockClient((request) async {
          calls++;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final page = (body['variables'] as Map)['page'] as int;
          return http.Response(
            _schedulePage(
              airingAt: airingAt + page,
              hasNext: page < 3,
              title: page == 1 ? 'One Piece' : 'Title $page',
            ),
            200,
          );
        }),
      );

      final entries = await service.scheduleWeek(now: DateTime(2026, 12, 9));

      expect(calls, 3);
      expect(entries.length, 3);
      expect(entries.map((e) => e.title), contains('One Piece'));
    });

    test('asks for the local Monday to Monday window', () async {
      final monday = DateTime(2026, 12, 7);
      final service = AniListService(
        client: MockClient((request) async {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final vars = body['variables'] as Map;
          final from = vars['from'] as int;
          final to = vars['to'] as int;
          expect(from, monday.millisecondsSinceEpoch ~/ 1000 - 1);
          expect(
            to,
            monday.add(const Duration(days: 7)).millisecondsSinceEpoch ~/ 1000,
          );
          return http.Response(
            _schedulePage(airingAt: from, hasNext: false),
            200,
          );
        }),
      );

      // Wednesday falls in the week starting Monday the 7th.
      await service.scheduleWeek(now: DateTime(2026, 12, 9, 15));
    });

    test('serves a second open from memory without another request',
        () async {
      var calls = 0;
      final airingAt =
          DateTime(2026, 12, 9, 12).millisecondsSinceEpoch ~/ 1000;
      final client = MockClient((_) async {
        calls++;
        return http.Response(
          _schedulePage(airingAt: airingAt, hasNext: false),
          200,
        );
      });
      final service = AniListService(client: client);

      await service.scheduleWeek(now: DateTime(2026, 12, 9));
      await service.scheduleWeek(now: DateTime(2026, 12, 10));

      expect(calls, 1);
    });

    test('a new run reads the persisted week before hitting the network',
        () async {
      final airingAt =
          DateTime(2026, 12, 9, 12).millisecondsSinceEpoch ~/ 1000;
      final first = AniListService(
        client: MockClient((_) async => http.Response(
              _schedulePage(airingAt: airingAt, hasNext: false),
              200,
            )),
      );
      await first.scheduleWeek(now: DateTime(2026, 12, 9));

      var calls = 0;
      final second = AniListService(
        client: MockClient((_) async {
          calls++;
          return http.Response('{}', 200);
        }),
      );
      final entries = await second.scheduleWeek(now: DateTime(2026, 12, 11));

      expect(calls, 0);
      expect(entries.single.title, 'One Piece');
    });

    test('a non-200 page yields an empty schedule instead of throwing',
        () async {
      final service = AniListService(
        client: MockClient((_) async => http.Response('nope', 500)),
      );

      expect(await service.scheduleWeek(now: DateTime(2026, 12, 9)), isEmpty);
    });
  });
}
