import 'package:animego/core/Global.dart';
import 'package:animego/core/model/AnimeDetailedInfo.dart';
import 'package:animego/core/model/AnimeGenre.dart';
import 'package:animego/core/model/AnimeInfo.dart';
import 'package:animego/core/model/BasicAnime.dart';
import 'package:animego/core/model/EpisodeSection.dart';
import 'package:animego/core/model/EpisodelInfo.dart';
import 'package:animego/core/model/WatchEntry.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/AnimeDetailPage.dart';
import 'package:animego/ui/widget/SearchAnimeButton.dart';
import 'package:animego/ui/widget/detail/EpisodeButtonList.dart';
import 'package:animego/ui/widget/detail/EpisodeSectionChips.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../source/fake_source.dart';

class _DetailSource extends FakeSource {
  _DetailSource({this.count = 2});

  final int count;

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
        for (var i = 1; i <= count; i++)
          EpisodeInfo.create(name: 'Episode $i', link: '$i'),
      ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Global().init();
    Global().clearHistory();
    await SourceManager().init();
    SourceManager().register(_DetailSource());
    await SourceManager().select('fake');
  });

  testWidgets('section chips show labels without a dangling dash',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EpisodeSectionChips(
            labels: const ['1', '1 - 1000'],
            selectedIndex: null,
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

  test('episodes are chunked by 50', () {
    final episodes = [
      for (var i = 1; i <= 120; i++)
        EpisodeInfo.create(name: 'Episode $i', link: '$i'),
    ];
    final chunks = chunkEpisodes(episodes);

    expect(chunks.map((c) => c.length).toList(), [50, 50, 20]);
    expect(chunks[1].first.name, 'Episode 51');
    expect(chunks[2].last.name, 'Episode 120');
  });

  testWidgets('episode list is above genre and summary, count fills in', (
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
    expect(find.text('Watch Episode 1'), findsOneWidget);

    final episodeY = tester.getTopLeft(find.text('Episode List')).dy;
    final genreY = tester.getTopLeft(find.text('Genre')).dy;
    final summaryY = tester.getTopLeft(find.text('Summary')).dy;
    expect(episodeY, lessThan(genreY));
    expect(genreY, lessThan(summaryY));
  });

  testWidgets('long shows get range chips of 50', (tester) async {
    SourceManager().register(_DetailSource(count: 120));
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: AnimeDetailPage(
          info: AnimeInfo.create(name: 'Case Closed', link: '258', detailed: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 - 50'), findsOneWidget);
    expect(find.text('51 - 100'), findsOneWidget);
    expect(find.text('101 - 120'), findsOneWidget);
  });

  testWidgets('continue button shows last watched time and episode', (
    tester,
  ) async {
    Global().saveWatchEntry(WatchEntry(
      episodeLink: '2',
      episodeName: '[Episode 2] Case Closed',
      animeName: 'Case Closed',
      positionSec: 754,
      durationSec: 1400,
    ));
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: AnimeDetailPage(
          info: AnimeInfo.create(name: 'Case Closed', link: '258', detailed: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Continue Episode 2 · 12:34'), findsOneWidget);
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
