import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/HomeShell.dart';
import 'package:animego/ui/page/MorePage.dart';
import 'package:animego/ui/page/ListPage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../source/fake_source.dart';

Future<void> _useFakeSource() async {
  SharedPreferences.setMockInitialValues({});
  await SourceManager().init();
  SourceManager().register(FakeSource());
  await SourceManager().select('fake');
}

void _setWidth(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('phones get a bottom navigation bar with the five tabs',
      (tester) async {
    await _useFakeSource();
    _setWidth(tester, 400);

    await tester.pumpWidget(const MaterialApp(home: HomeShell()));
    await tester.pump();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);

    final bar = find.byType(NavigationBar);
    for (final label in ['Latest', 'Schedule', 'List', 'History', 'More']) {
      expect(
        find.descendant(of: bar, matching: find.text(label)),
        findsOneWidget,
        reason: '$label should be a destination',
      );
    }
  });

  testWidgets('wide screens get a navigation rail instead', (tester) async {
    await _useFakeSource();
    _setWidth(tester, 1200);

    await tester.pumpWidget(const MaterialApp(home: HomeShell()));
    await tester.pump();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('tapping a destination swaps the indexed stack', (tester) async {
    await _useFakeSource();
    _setWidth(tester, 400);

    await tester.pumpWidget(const MaterialApp(home: HomeShell()));
    await tester.pump();

    final bar = find.byType(NavigationBar);
    await tester.tap(
      find.descendant(of: bar, matching: find.text('History')),
    );
    await tester.pump();

    final stack = tester.widget<IndexedStack>(find.byType(IndexedStack));
    expect(stack.index, 3);
  });

  testWidgets('More lists favourites, torrents and settings', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: MorePage()));

    expect(find.text('Favourites'), findsOneWidget);
    expect(find.text('Nyaa Torrents'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('List shows browse shortcuts before a query', (tester) async {
    await _useFakeSource();

    await tester.pumpWidget(const MaterialApp(home: ListPage()));
    await tester.pump();

    expect(find.text('Seasonal'), findsOneWidget);
    expect(find.text('Movie'), findsOneWidget);
    expect(find.text('Popular'), findsOneWidget);
    expect(find.text('Genres'), findsOneWidget);
  });
}
