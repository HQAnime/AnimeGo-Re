import 'package:animego/core/Util.dart';
import 'package:animego/ui/shell/MaterialComponents.dart';
import 'package:animego/ui/shell/windows/FluentComponents.dart';
import 'package:material_ui/material_ui.dart';

/// The pieces of a shared page that look or behave differently per shell.
///
/// One base UI stays neutral and asks the provider for these; the Material
/// and Fluent shells each provide their own set, and future iOS or macOS
/// shells do the same without touching the shared pages.
@immutable
class ShellComponents {
  const ShellComponents({
    required this.cardTap,
    required this.loading,
    required this.bottomProgress,
    required this.pullToRefresh,
    required this.primaryButton,
    required this.iconButton,
    required this.showMessage,
  });

  /// Wraps a card so it can be tapped: ink on Material, a plain gesture
  /// elsewhere, since Fluent has no ink layer. The first card autofocuses
  /// for keyboard and controller traversal.
  final Widget Function(BuildContext context,
      {required VoidCallback onTap,
      required Widget child,
      bool autofocus}) cardTap;

  /// The spinner shown while the first page loads.
  final Widget Function(BuildContext context) loading;

  /// The thin bar shown while more pages load.
  final Widget Function(BuildContext context) bottomProgress;

  /// Pull-to-refresh around the results; desktop shells pass the child
  /// through, they have no touch to pull with.
  final Widget Function(BuildContext context,
      {required Future<void> Function() onRefresh, required Widget child})
      pullToRefresh;

  /// A filled button with an icon, like the Cloudflare verify action.
  final Widget Function(BuildContext context,
      {required IconData icon, required String label, required VoidCallback onPressed})
      primaryButton;

  /// A round icon button, like the retry action in the empty state.
  final Widget Function(BuildContext context,
      {required IconData icon, required VoidCallback onPressed}) iconButton;

  /// Reports a short result message; a snackbar on Material, a no-op where
  /// the shell has no message surface yet.
  final void Function(BuildContext context, String message) showMessage;
}

/// Provides the [ShellComponents] the shared pages below should draw with.
///
/// Shells wrap their content once to override the platform default; without
/// a provider the components follow the platform, so no shell has to wrap
/// just to get its own set.
class ShellComponentsProvider extends StatelessWidget {
  const ShellComponentsProvider({
    super.key,
    required this.components,
    required this.child,
  });

  final ShellComponents components;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _ShellComponentsInherited(
      components: components,
      child: child,
    );
  }
}

class _ShellComponentsInherited extends InheritedWidget {
  const _ShellComponentsInherited({
    required this.components,
    required super.child,
  });

  final ShellComponents components;

  @override
  bool updateShouldNotify(_ShellComponentsInherited oldWidget) =>
      components != oldWidget.components;
}

/// The components the current shell provides, or the platform default:
/// Fluent on Windows, Material everywhere else.
ShellComponents shellComponentsOf(BuildContext context) {
  final inherited =
      context.getInheritedWidgetOfExactType<_ShellComponentsInherited>();
  if (inherited != null) return inherited.components;
  return isWindowsClient ? fluentShellComponents : materialShellComponents;
}