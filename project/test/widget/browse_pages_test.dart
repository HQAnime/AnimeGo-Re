import 'package:animego/core/model/AnimeInfo.dart';
import 'package:animego/core/source/AnimeSource.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/GenrePage.dart';
import 'package:animego/ui/page/ListPage.dart';
import 'package:animego/ui/page/SeasonalAnime.dart';
import 'package:animego/ui/widget/AnimeGrid.dart';
import 'package:animego/core/AppLocalizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../source/fake_source.dart';

class _ListSource extends FakeSource {
  final List<BrowseKind> browsed = [];
  final List<String> genres = [];

  @override
  Future<List<AnimeInfo>> browse(BrowseKind kind, {int page = 1}) async {
    browsed.add(kind);
    return [
      AnimeInfo.create(
        name: 'Season Show',
        link: 'season-1',
        episode: '12',
        detailed: true,
      ),
    ];
  }

  @override
  Future<List<AnimeInfo>> genre(String genre, {int page = 1}) async {
    genres.add(genre);
    return [
      AnimeInfo.create(
        name: 'Genre Show',
        link: 'genre-1',
        episode: '24',
        detailed: true,
      ),
    ];
  }
}

Future<_ListSource> _useListSource() async {
  SharedPreferences.setMockInitialValues({});
  await SourceManager().init();
  final source = _ListSource();
  SourceManager().register(source);
  await SourceManager().select('fake');
  return source;
}

void _setSize(WidgetTester tester, double width, double height) {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('grid fits three columns on a phone and more on wide screens',
      (tester) async {
    await _useListSource();
    _setSize(tester, 400, 800);

    await tester.pumpWidget(
      MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: AnimeGrid(
            loadPage: (page) async => [
              AnimeInfo.create(
                name: 'Show',
                link: '1',
                episode: '1',
                detailed: true,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    var delegate = tester.widget<GridView>(find.byType(GridView)).gridDelegate
        as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 3);

    _setSize(tester, 1200, 800);
    await tester.pumpAndSettle();

    delegate = tester.widget<GridView>(find.byType(GridView)).gridDelegate
        as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 7);
  });

  testWidgets('seasonal uses the source seasonal feed', (tester) async {
    final source = await _useListSource();

    await tester.pumpWidget(const MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,home: SeasonalAnime()));
    await tester.pumpAndSettle();

    expect(source.browsed, contains(BrowseKind.seasonal));
    expect(find.text('Season Show'), findsOneWidget);
    expect(find.byType(AnimeGrid), findsOneWidget);
  });

  testWidgets('a genre page can be opened and backed out of', (tester) async {
    await _useListSource();
    _setSize(tester, 800, 1200);

    await tester.pumpWidget(const MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,home: ListPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Genres'));
    await tester.pumpAndSettle();

    final action = find.text('Action');
    await tester.ensureVisible(action);
    await tester.tap(action);
    await tester.pumpAndSettle();

    expect(find.byType(GenrePage), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    expect(find.text('Genre Show'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.byType(GenrePage), findsNothing);
    expect(find.byType(ListPage), findsOneWidget);
  });
}
