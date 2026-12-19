import 'package:animego/ui/shell/ShellComponents.dart';
import 'package:material_ui/material_ui.dart';

/// The Material set: ink taps, Material buttons and a snackbar for
/// messages. This is also the fallback for shells that provide nothing.
final ShellComponents materialShellComponents = ShellComponents(
  // The tap target owns the card's focus node, so autofocus lands on the
  // node Focus.of finds and traversal starts from the first card.
  cardTap: (context,
          {required onTap, required child, autofocus = false}) =>
      InkWell(
        onTap: onTap,
        autofocus: autofocus,
        borderRadius: BorderRadius.circular(12),
        child: child,
      ),
  loading: (context) => const Center(
    child: CircularProgressIndicator(),
  ),
  bottomProgress: (context) => const Align(
    alignment: Alignment.bottomCenter,
    child: LinearProgressIndicator(),
  ),
  pullToRefresh: (context, {required onRefresh, required child}) =>
      RefreshIndicator(onRefresh: onRefresh, child: child),
  primaryButton: (context,
          {required icon, required label, required onPressed}) =>
      FilledButton.icon(
        icon: Icon(icon),
        label: Text(label),
        onPressed: onPressed,
      ),
  iconButton: (context, {required icon, required onPressed}) => IconButton(
    onPressed: onPressed,
    icon: Icon(icon),
  ),
  showMessage: (context, message) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      ),
);