import 'package:animego/core/Global.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/Settings.dart';
import 'package:animego/ui/widget/AppInputHandler.dart';
import 'package:animego/core/AppLocalizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../source/fake_source.dart';

Widget _app(Widget home) {
  final key = GlobalKey<NavigatorState>();
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    navigatorKey: key,
    builder: (context, child) => AppInputHandler(
      navigatorKey: key,
      gamepadEvents: const Stream.empty(),
      child: child ?? const SizedBox.shrink(),
    ),
    home: home,
  );
}

bool _focusInside<T extends Widget>() {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  return context.findAncestorWidgetOfExactType<T>() != null ||
      context.widget is T;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Global().init();
    Global().fontScale = 1.0;
    await SourceManager().init();
    SourceManager().register(FakeSource());
    await SourceManager().select('fake');
  });

  testWidgets('text size slider uses left and right only', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_app(const Settings()));
    await tester.pumpAndSettle();

    // Tab to the text size slider.
    var guard = 0;
    while (!_focusInside<Slider>() && guard++ < 10) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(_focusInside<Slider>(), isTrue);

    final before = Global().fontScale;

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    final afterRight = Global().fontScale;
    expect(afterRight, greaterThan(before));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(Global().fontScale, closeTo(before, 1e-9));

    await tester.sendKeyEvent(LogicalKeyboardKey.keyD);
    await tester.pump();
    expect(Global().fontScale, closeTo(afterRight, 1e-9));

    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump();
    expect(Global().fontScale, closeTo(before, 1e-9));

    // Down leaves the slider for Force dark mode.
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(_focusInside<Slider>(), isFalse);
    expect(
      Focus.of(tester.element(find.text('Force dark mode'))).hasFocus,
      isTrue,
    );

    // Up returns to the text size slider, then up again reaches Ask which
    // player to use.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW);
    await tester.pump();
    expect(_focusInside<Slider>(), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(_focusInside<Slider>(), isFalse);
    expect(
      Focus.of(tester.element(find.text('Ask which player to use'))).hasFocus,
      isTrue,
    );

    // Down again and WASD down goes back to Force dark mode.
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.pump();
    expect(_focusInside<Slider>(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.pump();
    expect(
      Focus.of(tester.element(find.text('Force dark mode'))).hasFocus,
      isTrue,
    );
  });
}
