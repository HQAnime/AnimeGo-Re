import 'dart:convert';

import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/core/source/anilist/AniListService.dart';
import 'package:animego/ui/page/SchedulePage.dart';
import 'package:animego/ui/page/SearchAnime.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../source/fake_source.dart';

AniListService _serviceReturning({
  required int airingAt,
  String title = 'Frieren',
  bool fail = false,
}) {
  final client = MockClient((_) async {
    if (fail) return http.Response('nope', 500);
    return http.Response(
      jsonEncode({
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
                    'native': title,
                  },
                  'coverImage': {'large': 'https://x/c.jpg'},
                },
              }
            ],
          }
        }
      }),
      200,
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
      MaterialApp(home: SchedulePage(service: service)),
    );
    await tester.pumpAndSettle();

    for (final day in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']) {
      expect(find.text(day), findsOneWidget);
    }
    expect(find.text('Frieren'), findsOneWidget);
    expect(find.text('12:00 · Ep 4'), findsOneWidget);

    final tabs = tester.widget<DefaultTabController>(
      find.byType(DefaultTabController),
    );
    expect(tabs.initialIndex, today.weekday - 1);
  });

  testWidgets('shows a retry state when the schedule cannot load',
      (tester) async {
    final service = _serviceReturning(airingAt: 0, fail: true);

    await tester.pumpWidget(
      MaterialApp(home: SchedulePage(service: service)),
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
      MaterialApp(home: SchedulePage(service: service)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Frieren'));
    await tester.pumpAndSettle();

    expect(find.byType(SearchAnime), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, 'Frieren');
  });
}
