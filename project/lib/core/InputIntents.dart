import 'package:flutter/widgets.dart';

/// Move focus in [direction]. Screens like the player can intercept this to
/// seek instead of moving focus.
class NavigateIntent extends Intent {
  const NavigateIntent(this.direction);

  final TraversalDirection direction;
}

/// Go back: close the player or pop the current page/dialog.
class BackIntent extends Intent {
  const BackIntent();
}

/// Switch the home tabs by [step]. Used by controller shoulder buttons.
class SwitchTabIntent extends Intent {
  const SwitchTabIntent(this.step);

  final int step;
}
