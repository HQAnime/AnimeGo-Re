import 'dart:convert';

import 'package:animego/core/model/AnimeInfo.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/core/source/anilist/AniListService.dart';
import 'package:animego/core/source/bangumi/BangumiService.dart';
import 'package:animego/ui/page/AnimeDetailPage.dart';
import 'package:animego/ui/page/SchedulePage.dart';
import 'package:animego/ui/page/SearchAnime.dart';
import 'package:animego/ui/widget/AnimeCard.dart';
import 'package:animego/core/AppLocalizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../source/fake_source.dart';

/// A Chinese-style source that only knows one title.
class _NativeTitleSource extends FakeSource {
  _NativeTitleSource(this.knownTitle);

  final String knownTitle;
  final List<String> queried = [];

  @override
  bool get prefersNativeTitles => true;

  @override
  Future<List<AnimeInfo>> search(String keyword, {int page = 1}) async {
    queried.add(keyword);
    if (keyword != knownTitle) return [];
    return [
      AnimeInfo.create(
        name: knownTitle,
        link: '25524',
        episode: '全28集',
        detailed: true,
      ),
    ];
  }
}

BangumiService _bangumiReturning(String chineseTitle) {
  final client = MockClient((_) async {
    return http.Response.bytes(
      utf8.encode(jsonEncode({
        'list': [
          {'name_cn': chineseTitle, 'name': 'original'},
        ],
      })),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
  return BangumiService(client: client);
}

AniListService _serviceReturning({
  required int airingAt,
  String title = 'Frieren',
  String? native,
  bool fail = false,
}) {
  final client = MockClient((_) async {
    if (fail) return http.Response('nope', 500);
    return http.Response.bytes(
      utf8.encode(jsonEncode({
        'data': {
          'Page': {
            'pageInfo': {'hasNextPage': false},
            'airingSchedules': [
              {
                'airingAt': airingAt,
                'episode': 4,
                'media': {
                  'id': 154587,
                  'title': {
                    'romaji': title,
                    'english': title,
                    'native': native ?? title,
                  },
                  'coverImage': {'large': null},
                },
              }
            ],
          }
        }
      })),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
  return AniListService(client: client);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SourceManager().init();
    SourceManager().register(FakeSource());
    await SourceManager().select('fake');
  });

  testWidgets('shows the seven weekdays and today is selected', (tester) async {
    final today = DateTime.now();
    final noon = DateTime(today.year, today.month, today.day, 12);
    final service = _serviceReturning(
      airingAt: noon.millisecondsSinceEpoch ~/ 1000,
    );

    await tester.pumpWidget(
      MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,home: SchedulePage(service: service)),
    );
    await tester.pumpAndSettle();

    for (final day in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']) {
      expect(find.text(day), findsOneWidget);
    }
    expect(find.text('Frieren'), findsOneWidget);
    expect(find.text('12:00 Ep4'), findsOneWidget);
    expect(find.byType(AnimeCard), findsOneWidget);

    final tabs = tester.widget<DefaultTabController>(
      find.byType(DefaultTabController),
    );
    expect(tabs.initialIndex, today.weekday - 1);
  });

  testWidgets('shows a retry state when the schedule cannot load',
      (tester) async {
    final service = _serviceReturning(airingAt: 0, fail: true);

    await tester.pumpWidget(
      MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,home: SchedulePage(service: service)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not load the schedule'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
  });

  testWidgets('tapping a show with no source match opens search prefilled',
      (tester) async {
    final today = DateTime.now();
    final noon = DateTime(today.year, today.month, today.day, 12);
    final service = _serviceReturning(
      airingAt: noon.millisecondsSinceEpoch ~/ 1000,
      title: 'Frieren',
    );

    await tester.pumpWidget(
      MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,home: SchedulePage(service: service)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Frieren'));
    await tester.pumpAndSettle();

    expect(find.byType(SearchAnime), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, 'Frieren');
  });

  testWidgets('native-title sources search the native title first',
      (tester) async {
    final source = _NativeTitleSource('葬送のフリーレン');
    SourceManager().register(source);

    final today = DateTime.now();
    final noon = DateTime(today.year, today.month, today.day, 12);
    final service = _serviceReturning(
      airingAt: noon.millisecondsSinceEpoch ~/ 1000,
      title: 'Frieren',
      native: '葬送のフリーレン',
    );

    await tester.pumpWidget(
      MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,home: SchedulePage(service: service)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Frieren'));
    await tester.pumpAndSettle();

    expect(source.queried.first, '葬送のフリーレン');
    expect(find.byType(AnimeDetailPage), findsOneWidget);
  });

  testWidgets('chinese title from bangumi is tried when direct search misses',
      (tester) async {
    final source = _NativeTitleSource('战车椅子');
    SourceManager().register(source);

    final today = DateTime.now();
    final noon = DateTime(today.year, today.month, today.day, 12);
    final service = _serviceReturning(
      airingAt: noon.millisecondsSinceEpoch ~/ 1000,
      title: 'TANK CHAIR',
      native: 'TANK CHAIR-戦車椅子-',
    );

    await tester.pumpWidget(
      MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
        home: SchedulePage(
          service: service,
          bangumi: _bangumiReturning('战车椅子'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('TANK CHAIR'));
    await tester.pumpAndSettle();

    expect(source.queried, contains('战车椅子'));
    expect(find.byType(AnimeDetailPage), findsOneWidget);
  });
}
