import 'package:animego/core/model/AnimeDetailedInfo.dart';
import 'package:animego/core/model/AnimeGenre.dart';
import 'package:animego/core/model/AnimeInfo.dart';
import 'package:animego/core/model/BasicAnime.dart';
import 'package:animego/core/model/EpisodeSection.dart';
import 'package:animego/core/model/EpisodelInfo.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/AnimeDetailPage.dart';
import 'package:animego/ui/widget/SearchAnimeButton.dart';
import 'package:animego/ui/widget/detail/EpisodeSectionChips.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../source/fake_source.dart';

class _DetailSource extends FakeSource {
  @override
  Future<AnimeDetailedInfo?> detail(BasicAnime anime) async =>
      AnimeDetailedInfo.create(
        name: 'Case Closed',
        summary: 'A long running detective anime.',
        status: 'Currently Airing',
        genre: [AnimeGenre('动作')],
        episodes: [
          EpisodeSection.create(
            episodeStart: '1',
            episodeEnd: '',
            payload: '258',
          ),
        ],
        anilistId: 1,
      );

  @override
  Future<List<EpisodeInfo>> episodes(EpisodeSection section) async => [
        EpisodeInfo.create(name: 'Episode 1', link: '1'),
        EpisodeInfo.create(name: 'Episode 2', link: '2'),
      ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await SourceManager().init();
    SourceManager().register(_DetailSource());
    await SourceManager().select('fake');
  });

  testWidgets('section chip hides the dash when the end is unknown',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EpisodeSectionChips(
            sections: [
              EpisodeSection.create(episodeStart: '1', episodeEnd: ''),
              EpisodeSection.create(episodeStart: '1', episodeEnd: '1000'),
            ],
            selected: null,
            enabled: true,
            onTap: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('1'), findsOneWidget);
    expect(find.text('1 - '), findsNothing);
    expect(find.text('1 - 1000'), findsOneWidget);
  });

  testWidgets('episode list is above summary and count fills in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: AnimeDetailPage(
          info: AnimeInfo.create(
            name: 'Case Closed',
            link: '258',
            detailed: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 - 2'), findsOneWidget);
    expect(find.text('动作'), findsOneWidget);

    final episodeY = tester.getTopLeft(find.text('Episode List')).dy;
    final genreY = tester.getTopLeft(find.text('Genre')).dy;
    final summaryY = tester.getTopLeft(find.text('Summary')).dy;
    expect(episodeY, lessThan(genreY));
    expect(genreY, lessThan(summaryY));
  });

  testWidgets('search shortcuts are Google and ChatGPT only', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SearchAnimeButton(name: 'Frieren')),
      ),
    );

    expect(find.text('Google'), findsOneWidget);
    expect(find.text('ChatGPT'), findsOneWidget);
    expect(find.text('DuckDuckGo'), findsNothing);
  });
}
