import 'package:animego/ui/shell/ShellComponents.dart';
import 'package:material_ui/material_ui.dart';

/// Adaptive widgets for the shared pages: same call site on every shell,
/// platform-appropriate rendering underneath.
///
/// They only exist where Material and Fluent are a true drop-in for each
/// other. Pieces that are not (the card tap target, message surfaces) stay
/// in [ShellComponents], which the shell provides instead.
class AdaptiveLoading extends StatelessWidget {
  const AdaptiveLoading({super.key});

  @override
  Widget build(BuildContext context) {
    return shellComponentsOf(context).loading(context);
  }
}

/// The thin bar shown while more pages load, pinned to the bottom.
class AdaptiveBottomProgress extends StatelessWidget {
  const AdaptiveBottomProgress({super.key});

  @override
  Widget build(BuildContext context) {
    return shellComponentsOf(context).bottomProgress(context);
  }
}

/// Pull-to-refresh around scrollable content.
///
/// Desktop shells have no touch to pull with, so they pass the child
/// through and this widget stays a no-op there.
class AdaptivePullToRefresh extends StatelessWidget {
  const AdaptivePullToRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return shellComponentsOf(context).pullToRefresh(
          context,
          onRefresh: onRefresh,
          child: child,
        );
  }
}

/// A filled button with a leading icon and a label.
///
/// The icon is a Material [IconData]; each shell maps the ones it knows to
/// its own icon set.
class AdaptiveFilledButton extends StatelessWidget {
  const AdaptiveFilledButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return shellComponentsOf(context).primaryButton(
          context,
          icon: icon,
          label: label,
          onPressed: onPressed,
        );
  }
}

/// A round icon button.
class AdaptiveIconButton extends StatelessWidget {
  const AdaptiveIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
  });

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return shellComponentsOf(context).iconButton(
          context,
          icon: icon,
          onPressed: onPressed,
        );
  }
}