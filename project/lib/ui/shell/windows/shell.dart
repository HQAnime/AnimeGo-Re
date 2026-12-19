import 'package:animego/core/AppLocalizations.dart';
import 'package:animego/core/Global.dart';
import 'package:animego/core/InputIntents.dart';
import 'package:animego/ui/shell/windows/latest_page.dart';
import 'package:animego/ui/shell/windows/settings_page.dart';
import 'package:animego/ui/widget/AppInputHandler.dart';
import 'package:fluent_ui/fluent_ui.dart';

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
          return const WindowsHome();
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
/// Mode thresholds and behaviour:
/// https://learn.microsoft.com/en-us/windows/apps/develop/ui/controls/navigationview
class WindowsHome extends StatefulWidget {
  const WindowsHome({super.key});

  @override
  State<WindowsHome> createState() => _WindowsHomeState();
}

class _WindowsHomeState extends State<WindowsHome> {
  static const _tabCount = 5;

  int _index = 0;

  // The view state is public, which gives us closePane() for the overlays:
  // https://github.com/bdlukaa/fluent_ui/blob/master/lib/src/controls/navigation/navigation_view/view.dart
  final _navKey = GlobalKey<NavigationViewState>();

  List<PaneItem> _items(AppLocalizations l10n) => [
        PaneItem(
          icon: const Icon(WindowsIcons.video),
          title: Text(l10n.latest),
          body: const WindowsLatestPage(),
        ),
        PaneItem(
          icon: const Icon(WindowsIcons.calendar),
          title: Text(l10n.schedule),
          body: const _PlaceholderPage(),
        ),
        PaneItem(
          icon: const Icon(WindowsIcons.search),
          title: Text(l10n.search),
          body: const _PlaceholderPage(),
        ),
        PaneItem(
          icon: const Icon(WindowsIcons.history),
          title: Text(l10n.history),
          body: const _PlaceholderPage(),
        ),
        PaneItem(
          icon: const Icon(WindowsIcons.more),
          title: Text(l10n.more),
          body: const _MorePage(),
        ),
      ];

  void _select(int index) {
    if (index != _index) setState(() => _index = index);
    // fluent_ui never closes the overlay after a pick: its onItemSelected
    // callback is dead code in _OpenNavigationPane, so do it here.
    _navKey.currentState?.closePane();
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
          key: _navKey,
          pane: NavigationPane(
            selected: _index,
            onChanged: _select,
            items: _items(l10n),
            toggleButton: const _PaneToggleButton(),
          ),
        ),
      ),
    );
  }
}

/// Windows 11 Settings keeps no hamburger while the full pane fits, it goes
/// to one only when the window is too narrow for the labels:
/// https://learn.microsoft.com/en-us/windows/apps/develop/ui/controls/navigationview
/// fluent_ui would draw a dead toggle in expanded mode, so hide it there.
class _PaneToggleButton extends StatelessWidget {
  const _PaneToggleButton();

  @override
  Widget build(BuildContext context) {
    final view = NavigationView.of(context);
    if (view.displayMode == PaneDisplayMode.expanded) {
      return const SizedBox.shrink();
    }
    return const PaneToggleButton();
  }
}

/// The More destination. For now it is just the way into settings; favourites
/// and torrents arrive with their own ports.
class _MorePage extends StatelessWidget {
  const _MorePage();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ScaffoldPage(
      header: PageHeader(title: Text(l10n.more)),
      content: ListView(
        children: [
          ListTile(
            title: Text(l10n.settings),
            subtitle: Text(l10n.settingsSubtitle),
            onPressed: () => Navigator.of(context).push(
              FluentPageRoute<void>(
                builder: (_) => const WindowsSettingsPage(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Stand-in until the real pages are ported to Fluent.
///
/// The header stays fixed on purpose: pane labels are the way to tell the
/// destinations apart, a per tab title would only repeat them.
class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage();

  @override
  Widget build(BuildContext context) {
    return const ScaffoldPage(
      header: PageHeader(title: Text('Fluent shell')),
      content: Center(child: Text('Fluent shell is wired up.')),
    );
  }
}