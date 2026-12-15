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
/// Five destinations: Latest episodes, the weekly Schedule, List to search
/// past anime, History to resume, and More for the extras (torrents,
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
      label: 'List',
      icon: Icons.list_alt_outlined,
      selectedIcon: Icons.list_alt,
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

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.of(context).size.width >= 720;
    final body = IndexedStack(
      index: _index,
      children: _tabs.map((tab) => tab.page).toList(growable: false),
    );

    if (wide) {
      return Scaffold(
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
    }

    return Scaffold(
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

  void _select(int selected) {
    if (selected == _index) return;
    setState(() => _index = selected);
  }
}
