import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/model/AnimeInfo.dart';
import 'package:animego/ui/widget/AnimeCard.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Renders [child] inside a cell of the given size and reports any overflow.
///
/// The grid sizes its cells from the viewport, so a card that is too tall for
/// one throws an exception instead of clipping. That is how the 27px overflow
/// got shipped in the first place: nothing here exercised it.
Future<void> _pumpCard(
  WidgetTester tester, {
  required AnimeInfo info,
  required Size cell,
  double textScale = 1.0,
}) async {
  await tester.pumpWidget(
    MediaQuery.withClampedTextScaling(
      minScaleFactor: textScale,
      maxScaleFactor: textScale,
      child: Localizations(
        locale: const Locale('en'),
        delegates: AppLocalizations.localizationsDelegates,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: // Tooltip needs an Overlay above it.
              Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (context) => Material(
                  child: Center(
                    child: SizedBox(
                      width: cell.width,
                      height: cell.height,
                      child: AnimeCard(info: info),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

AnimeInfo _info({String? name, String? episode}) => AnimeInfo.create(
      name: name ?? '鬼灭之刃',
      link: '26109',
      coverImage: null,
      episode: episode,
    );

void main() {
  // A phone cell is narrow and tall. This is the shape that overflowed.
  testWidgets('fits a narrow phone cell', (tester) async {
    await _pumpCard(
      tester,
      info: _info(),
      cell: const Size(160, 260),
    );

    expect(tester.takeException(), isNull);
  });

  // The overflow came from a long title in a short cell. Both have to survive.
  testWidgets('survives a long title in a short cell', (tester) async {
    await _pumpCard(
      tester,
      info: _info(
        name: 'A Really Long Anime Title That Goes On And On For Ages',
        episode: '更新至12集',
      ),
      cell: const Size(150, 200),
    );

    expect(tester.takeException(), isNull);
  });

  // Large text scales every label. The card has to give up image space rather
  // than push the badge off the bottom.
  testWidgets('survives large text scaling', (tester) async {
    await _pumpCard(
      tester,
      info: _info(),
      cell: const Size(160, 240),
      textScale: 2.0,
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('survives a long badge', (tester) async {
    await _pumpCard(
      tester,
      info: _info(episode: '更新至第1024话'),
      cell: const Size(150, 220),
    );

    expect(tester.takeException(), isNull);
  });

  // A very wide short cell is the tablet case: plenty of width, no height.
  testWidgets('fits a wide tablet cell', (tester) async {
    await _pumpCard(
      tester,
      info: _info(),
      cell: const Size(300, 180),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('an extreme aspect ratio does not overflow', (tester) async {
    await _pumpCard(
      tester,
      info: _info(),
      cell: const Size(240, 120),
    );

    expect(tester.takeException(), isNull);
  });

  // Missing data should render a placeholder rather than crash or overflow.
  testWidgets('missing name and episode still fit', (tester) async {
    await _pumpCard(
      tester,
      info: AnimeInfo.create(name: null, link: '1', episode: null),
      cell: const Size(160, 240),
    );

    expect(tester.takeException(), isNull);
  });

  // The badge shows ?? when a source has no remarks. giriGiri returns an empty
  // string for unfinished titles, which must not collapse the row to nothing.
  testWidgets('an empty episode label still renders', (tester) async {
    await _pumpCard(
      tester,
      info: _info(episode: ''),
      cell: const Size(160, 240),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('tooltip includes the title and the blue badge text',
      (tester) async {
    await _pumpCard(
      tester,
      info: _info(name: 'Case Closed', episode: '01:00 Ep11'),
      cell: const Size(160, 240),
    );

    final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
    expect(tooltip.message, contains('Case Closed'));
    expect(tooltip.message, contains('01:00 Ep11'));
  });
}
