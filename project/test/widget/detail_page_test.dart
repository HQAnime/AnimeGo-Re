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
import 'package:animego/core/AppLocalizations.dart';
import 'package:material_ui/material_ui.dart';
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
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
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

  testWidgets('header has one cover, watch button and genres above episodes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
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
    expect(find.byKey(const Key('detail-cover')), findsOneWidget);
    expect(find.text('Category'), findsNothing);
    expect(find.text('Genre'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Google'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('ChatGPT'),
      ),
      findsOneWidget,
    );

    final genreY = tester.getTopLeft(find.text('动作')).dy;
    final watchY =
        tester.getTopLeft(find.byKey(const Key('continue-button'))).dy;
    final episodeY = tester.getTopLeft(find.text('Episode List')).dy;
    final summaryY = tester.getTopLeft(find.text('Summary')).dy;
    expect(genreY, lessThan(watchY));
    expect(watchY, lessThan(episodeY));
    expect(episodeY, lessThan(summaryY));
  });

  testWidgets('narrow header keeps one cover and puts watch below the row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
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

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('detail-cover')), findsOneWidget);
    expect(find.text('Watch Episode 1'), findsOneWidget);
    expect(find.text('动作'), findsOneWidget);
  });

  testWidgets('long shows get range chips of 50', (tester) async {
    SourceManager().register(_DetailSource(count: 120));
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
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
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
        home: AnimeDetailPage(
          info: AnimeInfo.create(name: 'Case Closed', link: '258', detailed: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Continue Episode 2 · 12:34'), findsOneWidget);
  });

  testWidgets('wide detail page puts episodes beside the header', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
        home: AnimeDetailPage(
          info: AnimeInfo.create(name: 'Case Closed', link: '258', detailed: true),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final cover = tester.getRect(find.byKey(const Key('detail-cover')));
    final watch = tester.getRect(find.byKey(const Key('continue-button')));
    final episode = tester.getRect(find.text('Episode List'));
    expect(episode.left, greaterThan(cover.right));
    expect(watch.bottom, closeTo(cover.bottom, 1.0));
    expect(find.text('Summary'), findsOneWidget);
    expect(find.text('Watch Episode 1'), findsOneWidget);
  });

  testWidgets('episode buttons use contrasting text on the primary colour', (
    tester,
  ) async {
    final scheme = ColorScheme.fromSeed(
      seedColor: Colors.blue,
      brightness: Brightness.dark,
    );
    await tester.pumpWidget(
      MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
        theme: ThemeData(useMaterial3: true, colorScheme: scheme),
        home: Scaffold(
          body: EpisodeButtonList(
            episodes: [EpisodeInfo.create(name: '1', link: '1')],
            onTap: (_) {},
          ),
        ),
      ),
    );

    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(
      button.style?.foregroundColor?.resolve(<WidgetState>{}),
      scheme.onPrimary,
    );
  });

  testWidgets('search shortcuts are Google and ChatGPT only', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SearchAnimeButton(name: 'Frieren')),
      ),
    );

    expect(find.text('Google'), findsOneWidget);
    expect(find.text('ChatGPT'), findsOneWidget);
    expect(find.text('DuckDuckGo'), findsNothing);
  });
}
