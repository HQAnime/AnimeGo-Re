import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/Global.dart';
import 'package:animego/core/Util.dart';
import 'package:animego/core/source/SourceManager.dart';
import 'package:animego/ui/page/HomeShell.dart';
import 'package:animego/ui/shell/windows/shell.dart';
import 'package:animego/ui/widget/AppInputHandler.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:material_ui/material_ui.dart';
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
  // Windows gets the Fluent shell, everything else keeps the Material one.
  runApp(isWindowsClient ? const WindowsShell() : const MyApp());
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
    Global.languageNotifier.addListener(_onAppearanceChanged);
  }

  @override
  void dispose() {
    Global.fontScaleNotifier.removeListener(_onAppearanceChanged);
    Global.forceDarkNotifier.removeListener(_onAppearanceChanged);
    Global.languageNotifier.removeListener(_onAppearanceChanged);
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
        locale: Global().language.locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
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
          return AppInputHandler(
            navigatorKey: _navigatorKey,
            child: MediaQuery(
              data: scaled,
              child: FocusTraversalGroup(
                policy: ReadingOrderTraversalPolicy(),
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          );
        },
        home: const _Root(),
      ),
    );
  }

  ThemeData _theme(ColorScheme scheme) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      // Stronger focus overlay for keyboard and controller navigation.
      focusColor: scheme.primary.withValues(alpha: 0.35),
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
          appBar: AppBar(
            title: Text(AppLocalizations.of(context).loading),
          ),
          body: const Center(child: CircularProgressIndicator()),
        );
      },
    );
  }
}
