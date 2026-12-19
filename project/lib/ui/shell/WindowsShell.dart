import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/Global.dart';
import 'package:animego/core/InputIntents.dart';
import 'package:animego/ui/widget/AppInputHandler.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb, TargetPlatform, defaultTargetPlatform;

/// Fluent has no dynamic palette, so the brand seed stays deep orange.
final AccentColor _brandAccent = AccentColor.swatch(const <String, Color>{
  'darkest': Color(0xff9d350e),
  'darker': Color(0xffb23e0f),
  'dark': Color(0xffd84d13),
  'normal': Color(0xffff5722),
  'light': Color(0xffff6838),
  'lighter': Color(0xffff794e),
  'lightest': Color(0xffff8a64),
});

/// True when running as the native Windows client.
bool get isWindowsClient =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;

/// The Windows shell: Fluent app chrome around the shared app logic.
class WindowsShell extends StatefulWidget {
  const WindowsShell({super.key});

  @override
  State<WindowsShell> createState() => _WindowsShellState();
}

class _WindowsShellState extends State<WindowsShell> {
  /// Lets the escape shortcut pop routes that were pushed by other widgets.
  static final _navigatorKey = GlobalKey<NavigatorState>();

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
    return FluentApp(
      navigatorKey: _navigatorKey,
      title: 'AnimeGo Re',
      locale: Global().language.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: FluentThemeData(
        brightness: Brightness.light,
        accentColor: _brandAccent,
      ),
      darkTheme: FluentThemeData(
        brightness: Brightness.dark,
        accentColor: _brandAccent,
      ),
      themeMode: _themeMode,
      builder: (context, child) {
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
      home: const _WindowsRoot(),
    );
  }
}

/// Loads local data before showing the home, same flow as the Material root.
class _WindowsRoot extends StatelessWidget {
  const _WindowsRoot();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: Global().init(),
      builder: (BuildContext context, AsyncSnapshot snapshot) {
        if (snapshot.hasData) {
          return const _WindowsHome();
        }
        return const Center(child: ProgressRing());
      },
    );
  }
}

/// The five destinations, same order as the Material home shell.
///
/// The pane display mode is left to [PaneDisplayMode.auto] so the navigation
/// collapses from open to compact to overlay as the window is resized.
class _WindowsHome extends StatefulWidget {
  const _WindowsHome();

  @override
  State<_WindowsHome> createState() => _WindowsHomeState();
}

class _WindowsHomeState extends State<_WindowsHome> {
  static const _tabCount = 5;

  int _index = 0;

  List<PaneItem> _items(AppLocalizations l10n) => [
        PaneItem(
          icon: const Icon(WindowsIcons.video),
          title: Text(l10n.latest),
          body: _PlaceholderPage(l10n.latest),
        ),
        PaneItem(
          icon: const Icon(WindowsIcons.calendar),
          title: Text(l10n.schedule),
          body: _PlaceholderPage(l10n.schedule),
        ),
        PaneItem(
          icon: const Icon(WindowsIcons.search),
          title: Text(l10n.search),
          body: _PlaceholderPage(l10n.search),
        ),
        PaneItem(
          icon: const Icon(WindowsIcons.history),
          title: Text(l10n.history),
          body: _PlaceholderPage(l10n.history),
        ),
        PaneItem(
          icon: const Icon(WindowsIcons.more),
          title: Text(l10n.more),
          body: _PlaceholderPage(l10n.more),
        ),
      ];

  void _select(int index) {
    if (index == _index) return;
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) _select(0);
      },
      child: Actions(
        actions: {
          SwitchTabIntent: CallbackAction<SwitchTabIntent>(onInvoke: (intent) {
            final next = (_index + intent.step) % _tabCount;
            if (next != _index) _select(next);
            return null;
          }),
        },
        child: NavigationView(
          pane: NavigationPane(
            selected: _index,
            onChanged: _select,
            items: _items(l10n),
          ),
        ),
      ),
    );
  }
}

/// Stand-in until the real pages are ported to Fluent.
class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return ScaffoldPage(
      header: PageHeader(title: Text(title)),
      content: const Center(child: Text('Fluent shell is wired up.')),
    );
  }
}