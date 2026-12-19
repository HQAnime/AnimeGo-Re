import 'dart:async';

import 'package:animego/core/model/AnimeInfo.dart';
import 'package:animego/core/source/AnimeSource.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/HomeShell.dart';
import 'package:animego/ui/widget/AnimeGrid.dart';
import 'package:animego/ui/widget/AppInputHandler.dart';
import 'package:animego/ui/widget/FocusOutline.dart';
import 'package:animego/core/AppLocalizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../source/fake_source.dart';

class _GridSource extends FakeSource {
  @override
  Future<List<AnimeInfo>> browse(BrowseKind kind, {int page = 1}) async {
    return [
      AnimeInfo.create(
        name: 'First Show',
        link: 'first',
        episode: '1',
        detailed: true,
      ),
      AnimeInfo.create(
        name: 'Second Show',
        link: 'second',
        episode: '2',
        detailed: true,
      ),
    ];
  }
}

Widget _app(
  Widget home, {
  GlobalKey<NavigatorState>? navigatorKey,
  Stream<NormalizedGamepadEvent>? gamepadEvents,
}) {
  final key = navigatorKey ?? GlobalKey<NavigatorState>();
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    navigatorKey: key,
    builder: (context, child) => AppInputHandler(
      navigatorKey: key,
      gamepadEvents: gamepadEvents ?? const Stream.empty(),
      child: child ?? const SizedBox.shrink(),
    ),
    home: home,
  );
}

Future<List<AnimeInfo>> _loadTwo(int page) async => [
      AnimeInfo.create(
        name: 'First Show',
        link: 'first',
        episode: '1',
        detailed: true,
      ),
      AnimeInfo.create(
        name: 'Second Show',
        link: 'second',
        episode: '2',
        detailed: true,
      ),
    ];

GamepadEvent _rawEvent({required String type, required String key}) =>
    GamepadEvent.parse({
      'gamepadId': '1',
      'time': 0,
      'type': type,
      'key': key,
      'value': 0.0,
    });

NormalizedGamepadEvent _buttonEvent(GamepadButton button, double value) =>
    NormalizedGamepadEvent(
      gamepadId: '1',
      timestamp: 0,
      button: button,
      value: value,
      rawEvent: _rawEvent(type: 'button', key: '${button.name}:$value'),
    );

NormalizedGamepadEvent _axisEvent(GamepadAxis axis, double value) =>
    NormalizedGamepadEvent(
      gamepadId: '1',
      timestamp: 0,
      axis: axis,
      value: value,
      rawEvent: _rawEvent(type: 'analog', key: '${axis.name}:$value'),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> useFakeSource() async {
    SharedPreferences.setMockInitialValues({});
    await SourceManager().init();
    SourceManager().register(_GridSource());
    await SourceManager().select('fake');
  }

  testWidgets('grid cards take focus and arrow keys move between them',
      (tester) async {
    await useFakeSource();
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: AnimeGrid(
            loadPage: _loadTwo,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(Focus.of(tester.element(find.text('First Show'))).hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();

    expect(
      Focus.of(tester.element(find.text('Second Show'))).hasFocus,
      isTrue,
    );
  });

  testWidgets('WASD moves focus like arrow keys', (tester) async {
    await useFakeSource();
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: AnimeGrid(
            loadPage: _loadTwo,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.pump();
    expect(
      Focus.of(tester.element(find.text('Second Show'))).hasFocus,
      isTrue,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump();
    expect(Focus.of(tester.element(find.text('First Show'))).hasFocus, isTrue);
  });

  testWidgets('WASD does not move focus while typing in a text field',
      (tester) async {
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: Column(
            children: [
              TextField(autofocus: true),
              TextButton(onPressed: null, child: Text('Other')),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.pump();

    final focus = FocusManager.instance.primaryFocus!;
    expect(
        focus.context!.findAncestorWidgetOfExactType<TextField>(), isNotNull);
  });

  testWidgets('Enter and controller A activate the focused control',
      (tester) async {
    final events = StreamController<NormalizedGamepadEvent>.broadcast();
    addTearDown(events.close);
    var enterTaps = 0;
    var aTaps = 0;
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Row(
            children: [
              FocusOutline(
                child: InkWell(
                  autofocus: true,
                  onTap: () => enterTaps++,
                  child: const SizedBox(
                    width: 80,
                    height: 40,
                    child: Text('Enter target'),
                  ),
                ),
              ),
              FocusOutline(
                child: InkWell(
                  onTap: () => aTaps++,
                  child: const SizedBox(
                    width: 80,
                    height: 40,
                    child: Text('A target'),
                  ),
                ),
              ),
            ],
          ),
        ),
        gamepadEvents: events.stream,
      ),
    );
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(enterTaps, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    events.add(_buttonEvent(GamepadButton.a, 1));
    await tester.pump();
    events.add(_buttonEvent(GamepadButton.a, 0));
    await tester.pump();
    expect(aTaps, 1);
  });

  testWidgets('Escape and controller B go back', (tester) async {
    final events = StreamController<NormalizedGamepadEvent>.broadcast();
    addTearDown(events.close);
    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(
        Scaffold(
          body: Center(
            child: FilledButton(
              onPressed: () {
                navKey.currentState!.push(
                  MaterialPageRoute<void>(
                    builder: (_) => const Scaffold(body: Text('Second page')),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
        navigatorKey: navKey,
        gamepadEvents: events.stream,
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Second page'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Second page'), findsNothing);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Second page'), findsOneWidget);

    events.add(_buttonEvent(GamepadButton.b, 1));
    await tester.pumpAndSettle();
    events.add(_buttonEvent(GamepadButton.b, 0));
    await tester.pumpAndSettle();
    expect(find.text('Second page'), findsNothing);
  });

  testWidgets('D-pad and analog stick move focus', (tester) async {
    await useFakeSource();
    final events = StreamController<NormalizedGamepadEvent>.broadcast();
    addTearDown(events.close);
    await tester.pumpWidget(
      _app(
        const Scaffold(
          body: AnimeGrid(
            loadPage: _loadTwo,
          ),
        ),
        gamepadEvents: events.stream,
      ),
    );
    await tester.pumpAndSettle();

    events.add(_buttonEvent(GamepadButton.dpadRight, 1));
    await tester.pump();
    events.add(_buttonEvent(GamepadButton.dpadRight, 0));
    await tester.pump();
    expect(
      Focus.of(tester.element(find.text('Second Show'))).hasFocus,
      isTrue,
    );

    events.add(_axisEvent(GamepadAxis.leftStickX, -0.8));
    await tester.pump();
    events.add(_axisEvent(GamepadAxis.leftStickX, 0));
    await tester.pump();
    expect(Focus.of(tester.element(find.text('First Show'))).hasFocus, isTrue);
  });

  testWidgets('home starts on the first card and arrows walk the grid',
      (tester) async {
    await useFakeSource();
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(const HomeShell()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(Focus.of(tester.element(find.text('First Show'))).hasFocus, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(
      Focus.of(tester.element(find.text('Second Show'))).hasFocus,
      isTrue,
    );
  });

  testWidgets('arrow keys can leave the grid and reach the tabs',
      (tester) async {
    await useFakeSource();
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(const HomeShell()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();

    final navLabel = find.descendant(
      of: find.byType(NavigationRail),
      matching: find.text('Search'),
    );
    expect(Focus.of(tester.element(navLabel)).hasFocus, isTrue);
  });

  testWidgets('escape goes back to Latest from another tab', (tester) async {
    await useFakeSource();
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(const HomeShell()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    await tester.sendKeyEvent(LogicalKeyboardKey.gameButtonRight1);
    await tester.pump();
    expect(
      tester.widget<IndexedStack>(find.byType(IndexedStack)).index,
      1,
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(
      tester.widget<IndexedStack>(find.byType(IndexedStack)).index,
      0,
    );
  });

  testWidgets('shoulder buttons switch tabs', (tester) async {
    await useFakeSource();
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(const HomeShell()));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.gameButtonRight1);
    await tester.pump();

    var stack = tester.widget<IndexedStack>(find.byType(IndexedStack));
    expect(stack.index, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.gameButtonLeft1);
    await tester.pump();

    stack = tester.widget<IndexedStack>(find.byType(IndexedStack));
    expect(stack.index, 0);
  });
}
