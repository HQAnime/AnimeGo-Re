import 'package:animego/core/InputIntents.dart';
import 'package:animego/ui/page/History.dart';
import 'package:animego/ui/page/LatestPage.dart';
import 'package:animego/ui/page/ListPage.dart';
import 'package:animego/ui/page/MorePage.dart';
import 'package:animego/ui/page/SchedulePage.dart';
import 'package:flutter/material.dart';

/// A single destination in the adaptive navigation.
class _TabSpec {
  const _TabSpec({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.page,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;
}

/// The home: content first, source second.
///
/// Five destinations: Latest episodes, the weekly Schedule, Search for past
/// anime, History to resume, and More for the extras (torrents,
/// favourites, settings). Phones get a bottom [NavigationBar], tablets and
/// desktops get a [NavigationRail]. All destinations stay alive in an
/// [IndexedStack] so switching never refetches a page.
class HomeShell extends StatefulWidget {
  const HomeShell({Key? key}) : super(key: key);

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _tabs = <_TabSpec>[
    _TabSpec(
      label: 'Latest',
      icon: Icons.new_releases_outlined,
      selectedIcon: Icons.new_releases,
      page: LatestPage(),
    ),
    _TabSpec(
      label: 'Schedule',
      icon: Icons.calendar_today_outlined,
      selectedIcon: Icons.calendar_today,
      page: SchedulePage(),
    ),
    _TabSpec(
      label: 'Search',
      icon: Icons.search_outlined,
      selectedIcon: Icons.search,
      page: ListPage(),
    ),
    _TabSpec(
      label: 'History',
      icon: Icons.history_outlined,
      selectedIcon: Icons.history,
      page: History(showAppBar: true),
    ),
    _TabSpec(
      label: 'More',
      icon: Icons.more_horiz_outlined,
      selectedIcon: Icons.more_horiz,
      page: MorePage(),
    ),
  ];

  int _index = 0;

  /// One root node per destination so focus can be remembered when switching
  /// tabs. These are plain focus nodes, not scopes, so arrow keys can still
  /// leave the page content and reach the navigation rail/bar.
  late final List<FocusNode> _tabNodes = List.generate(
    _tabs.length,
    (i) => FocusNode(
      debugLabel: 'tab-${_tabs[i].label}',
      canRequestFocus: false,
      skipTraversal: true,
    ),
  );
  final Map<int, FocusNode> _lastFocused = <int, FocusNode>{};

  @override
  void dispose() {
    for (final node in _tabNodes) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 720;
    final body = IndexedStack(
      index: _index,
      children: [
        for (var i = 0; i < _tabs.length; i++)
          Focus(
            focusNode: _tabNodes[i],
            canRequestFocus: false,
            skipTraversal: true,
            child: ExcludeFocus(
              excluding: i != _index,
              child: _tabs[i].page,
            ),
          ),
      ],
    );

    final Widget shell;
    if (wide) {
      shell = Scaffold(
        body: Row(
          children: <Widget>[
            SafeArea(
              right: false,
              child: NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: _select,
                labelType: NavigationRailLabelType.all,
                destinations: _tabs
                    .map(
                      (tab) => NavigationRailDestination(
                        icon: Icon(tab.icon),
                        selectedIcon: Icon(tab.selectedIcon),
                        label: Text(tab.label),
                      ),
                    )
                    .toList(growable: false),
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ],
        ),
      );
    } else {
      shell = Scaffold(
        body: body,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _select,
          destinations: _tabs
              .map(
                (tab) => NavigationDestination(
                  icon: Icon(tab.icon),
                  selectedIcon: Icon(tab.selectedIcon),
                  label: tab.label,
                ),
              )
              .toList(growable: false),
        ),
      );
    }

    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) {
          _select(0);
          _focusTab(0);
        }
      },
      child: Actions(
        actions: {
          SwitchTabIntent: CallbackAction<SwitchTabIntent>(onInvoke: (intent) {
            final next = (_index + intent.step) % _tabs.length;
            if (next == _index) return null;
            _select(next);
            _focusTab(next);
            return null;
          }),
        },
        child: shell,
      ),
    );
  }

  void _select(int selected) {
    if (selected == _index) return;
    final current = FocusManager.instance.primaryFocus;
    if (current != null &&
        current is! FocusScopeNode &&
        current.ancestors.contains(_tabNodes[_index])) {
      _lastFocused[_index] = current;
    }
    setState(() => _index = selected);
  }

  /// Moves focus into the newly selected destination, remembering the last
  /// focused control there or falling back to the first one.
  void _focusTab(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final remembered = _lastFocused[index];
      if (remembered != null &&
          remembered.canRequestFocus &&
          remembered.context != null) {
        remembered.requestFocus();
        return;
      }
      for (final node in _tabNodes[index].traversalDescendants) {
        if (node.canRequestFocus && node.context != null) {
          node.requestFocus();
          return;
        }
      }
    });
  }
}
