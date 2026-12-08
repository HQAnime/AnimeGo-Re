import 'package:animego/core/Global.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/HomeShell.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // media_kit needs this before any Player is created. Harmless until the
  // native player lands, so it goes in with the dependency.
  MediaKit.ensureInitialized();

  // Draw behind the status and navigation bars (Android 15+ / Material You).
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  await SourceManager().init();
  runApp(const MyApp());
}

// This widget is the root of the application.
class MyApp extends StatefulWidget {
  const MyApp({Key? key}) : super(key: key);

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  /// Lets the escape shortcut pop routes that were pushed by other widgets.
  static final _navigatorKey = GlobalKey<NavigatorState>();

  /// Used when the platform has no Material You colour palette (e.g. iOS).
  static final _fallbackLight =
      ColorScheme.fromSeed(seedColor: Colors.deepOrange);
  static final _fallbackDark = ColorScheme.fromSeed(
    seedColor: Colors.deepOrange,
    brightness: Brightness.dark,
  );

  @override
  void initState() {
    super.initState();
    Global.fontScaleNotifier.addListener(_onAppearanceChanged);
    Global.forceDarkNotifier.addListener(_onAppearanceChanged);
  }

  @override
  void dispose() {
    Global.fontScaleNotifier.removeListener(_onAppearanceChanged);
    Global.forceDarkNotifier.removeListener(_onAppearanceChanged);
    super.dispose();
  }

  void _onAppearanceChanged() => setState(() {});

  /// Follow the system unless the user forced dark in settings.
  ThemeMode get _themeMode {
    switch (Global().forceDark) {
      case true:
        return ThemeMode.dark;
      case false:
        return ThemeMode.light;
      default:
        return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    return DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) => MaterialApp(
        navigatorKey: _navigatorKey,
        title: 'AnimeGo Re',
        theme: _theme(lightDynamic ?? _fallbackLight),
        darkTheme: _theme(darkDynamic ?? _fallbackDark),
        themeMode: _themeMode,
        builder: (context, child) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          // Transparent bars so the content flows edge to edge.
          SystemChrome.setSystemUIOverlayStyle(
            SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness:
                  isDark ? Brightness.light : Brightness.dark,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarIconBrightness:
                  isDark ? Brightness.light : Brightness.dark,
              systemNavigationBarContrastEnforced: false,
            ),
          );
          // Scale every piece of text in the app from one place.
          final scaled = MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(Global().fontScale),
          );
          return MediaQuery(data: scaled, child: child ?? const SizedBox.shrink());
        },
        home: const _Root(),
        // Escape pops the current route, so a TV remote or desktop keyboard
        // always has one obvious way out of a page.
        shortcuts: {
          SingleActivator(LogicalKeyboardKey.escape):
              const _PopRouteIntent(),
        },
        actions: {
          _PopRouteIntent: CallbackAction<_PopRouteIntent>(
            onInvoke: (_) {
              _navigatorKey.currentState?.maybePop();
              return null;
            },
          ),
        },
      ),
    );
  }

  ThemeData _theme(ColorScheme scheme) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
    );
  }
}

/// Loads local data before showing the home.
class _Root extends StatelessWidget {
  const _Root({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: Global().init(),
      builder: (BuildContext context, AsyncSnapshot snapshot) {
        if (snapshot.hasData) {
          // Check for update after init has been done
          Global().checkForUpdate(context);
          return HomeShell();
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Loading...')),
          body: const Center(child: CircularProgressIndicator()),
        );
      },
    );
  }
}

/// Pops the top route. Bound to the escape key app wide.
class _PopRouteIntent extends Intent {
  const _PopRouteIntent();
}
