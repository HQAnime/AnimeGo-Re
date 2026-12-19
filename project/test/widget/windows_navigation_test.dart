import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/shell/ShellComponents.dart';
import 'package:animego/ui/shell/windows/FluentComponents.dart';
import 'package:animego/ui/shell/windows/shell.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../source/fake_source.dart';

Future<void> _useFakeSource() async {
  SharedPreferences.setMockInitialValues({});
  await SourceManager().init();
  SourceManager().register(FakeSource());
  await SourceManager().select('fake');
}

/// The pane auto display modes switch on the content width:
/// expanded at 1008 and up, compact down to 641, minimal below that.
Future<void> _pumpShell(
  WidgetTester tester, {
  required double width,
  double height = 800,
}) async {
  await _useFakeSource();
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    // The test platform isn't Windows, so the shell gets its Fluent
    // components the way a shell override would provide them.
    ShellComponentsProvider(
      components: fluentShellComponents,
      child: FluentApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const WindowsHome(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('desktop', () {
    testWidgets('wide windows keep the pane open with no hamburger',
        (tester) async {
      await _pumpShell(tester, width: 1400);

      // Windows 11 Settings style: the full pane fits, so no hamburger.
      expect(find.byType(PaneToggleButton), findsNothing);
      for (final label in ['Schedule', 'Search', 'History', 'More']) {
        expect(find.text(label), findsOneWidget);
      }
      // The open Latest page repeats its label in the page header, so the
      // pane's copy is the other one. Both live inside the NavigationView.
      expect(
        find.descendant(
          of: find.byType(NavigationView),
          matching: find.text('Latest'),
        ),
        findsNWidgets(2),
      );
    });

    testWidgets('picking a destination from the open pane keeps it open',
        (tester) async {
      await _pumpShell(tester, width: 1400);

      await tester.tap(find.text('Schedule'));
      await tester.pumpAndSettle();

      expect(find.text('Schedule'), findsOneWidget);
    });
  });

  group('tablet', () {
    testWidgets('portrait compact opens the overlay and picking closes it',
        (tester) async {
      await _pumpShell(tester, width: 768, height: 1024);

      // Icons only: the labels live in the overlay, not the strip.
      expect(find.byType(PaneToggleButton), findsOneWidget);
      expect(find.text('Schedule'), findsNothing);

      await tester.tap(find.byType(PaneToggleButton));
      await tester.pumpAndSettle();

      expect(find.text('Schedule'), findsOneWidget);

      // Picking a destination closes the overlay again.
      await tester.tap(find.text('Schedule'));
      await tester.pumpAndSettle();

      expect(find.text('Schedule'), findsNothing);
    });

    testWidgets('landscape compact opens the pane beside the content',
        (tester) async {
      // Above 800px the compact pane opens as a column, not an overlay, so
      // an outside tap is a content tap. Picking still brings it back down.
      // The threshold lives in fluent_ui's view.dart:
      // https://github.com/bdlukaa/fluent_ui/blob/master/lib/src/controls/navigation/navigation_view/view.dart
      await _pumpShell(tester, width: 900, height: 600);

      await tester.tap(find.byType(PaneToggleButton));
      await tester.pumpAndSettle();

      expect(find.text('Search'), findsOneWidget);

      await tester.tap(find.text('Search'));
      await tester.pumpAndSettle();

      expect(find.text('Search'), findsNothing);
    });

    testWidgets('compact narrow enough for an overlay dismisses on a tap outside',
        (tester) async {
      // At or below 800px the opened pane floats over the content and a tap
      // outside brings it back down.
      await _pumpShell(tester, width: 700, height: 600);

      await tester.tap(find.byType(PaneToggleButton));
      await tester.pumpAndSettle();

      expect(find.text('Search'), findsOneWidget);

      await tester.tapAt(const Offset(600, 300));
      await tester.pumpAndSettle();

      expect(find.text('Search'), findsNothing);
    });
  });

  group('phone', () {
    testWidgets('narrow windows hide the pane behind the hamburger',
        (tester) async {
      await _pumpShell(tester, width: 400);

      // The closed overlay sits off screen and brings its own button.
      expect(find.byType(PaneToggleButton), findsNWidgets(2));
      expect(find.text('History').hitTestable(), findsNothing);

      await tester.tap(find.byType(PaneToggleButton).hitTestable());
      await tester.pumpAndSettle();

      expect(find.text('History').hitTestable(), findsOneWidget);

      // Picking a destination closes the overlay.
      await tester.tap(find.text('History').hitTestable());
      await tester.pumpAndSettle();

      expect(find.text('History').hitTestable(), findsNothing);
    });

    testWidgets('small phones dismiss the overlay on an outside tap',
        (tester) async {
      await _pumpShell(tester, width: 360, height: 640);

      await tester.tap(find.byType(PaneToggleButton).hitTestable());
      await tester.pumpAndSettle();

      expect(find.text('More').hitTestable(), findsOneWidget);

      await tester.tapAt(const Offset(340, 320));
      await tester.pumpAndSettle();

      expect(find.text('More').hitTestable(), findsNothing);
    });
  });
}