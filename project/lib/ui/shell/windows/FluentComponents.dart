import 'package:animego/ui/shell/ShellComponents.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:material_ui/material_ui.dart' show Icons;

// Fluent ships its own icon set, so the icons the grid asks for are
// mapped here. Anything unmapped passes through unchanged.
IconData _fluentIcon(IconData icon) {
  final mapping = <IconData, IconData>{
    Icons.refresh: WindowsIcons.refresh,
    Icons.verified_user: WindowsIcons.shield,
  };
  return mapping[icon] ?? icon;
}

/// The Fluent set: plain gesture taps because Fluent has no ink layer,
/// Fluent progress and buttons, and no message surface yet, so messages
/// go nowhere for now.
final ShellComponents fluentShellComponents = ShellComponents(
  // Fluent cards don't take focus yet; keyboard traversal on Windows is
  // future work, so autofocus goes nowhere for now.
  cardTap: (context, {required onTap, required child, autofocus = false}) =>
      GestureDetector(
        onTap: onTap,
        child: child,
      ),
  loading: (context) => Center(child: ProgressRing()),
  bottomProgress: (context) => const Align(
    alignment: Alignment.bottomCenter,
    child: ProgressBar(),
  ),
  // Desktop has no touch to pull with, so refresh stays out of the way.
  pullToRefresh: (context, {required onRefresh, required child}) => child,
  primaryButton: (context,
          {required icon, required label, required onPressed}) =>
      Button(
        onPressed: onPressed,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_fluentIcon(icon)),
            const SizedBox(width: 8),
            Text(label),
          ],
        ),
      ),
  iconButton: (context, {required icon, required onPressed}) => IconButton(
    onPressed: onPressed,
    icon: Icon(_fluentIcon(icon)),
  ),
  showMessage: (context, message) {
    // Nowhere to put it yet: the Windows shell has no snackbar surface.
  },
);