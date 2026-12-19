import 'dart:async';

import 'package:animego/core/InputIntents.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:gamepads/gamepads.dart';

/// Global keyboard and controller input for the whole app.
///
/// Arrows and WASD move between focusable controls, Enter/Space/A activates,
/// Escape/B goes back, and shoulder buttons switch home tabs. D-pad presses and
/// analog stick movement feed the same directional navigation. Text fields keep
/// their normal typing behaviour.
class AppInputHandler extends StatefulWidget {
  const AppInputHandler({
    Key? key,
    required this.navigatorKey,
    required this.child,
    this.gamepadEvents,
  }) : super(key: key);

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  /// Injectable for tests. Defaults to the gamepads plugin stream.
  final Stream<NormalizedGamepadEvent>? gamepadEvents;

  @override
  State<AppInputHandler> createState() => _AppInputHandlerState();
}

class _AppInputHandlerState extends State<AppInputHandler> {
  static const _shortcuts = <ShortcutActivator, Intent>{
    SingleActivator(LogicalKeyboardKey.gameButtonB): BackIntent(),
    SingleActivator(LogicalKeyboardKey.goBack): BackIntent(),
    SingleActivator(LogicalKeyboardKey.gameButtonLeft1): SwitchTabIntent(-1),
    SingleActivator(LogicalKeyboardKey.gameButtonRight1): SwitchTabIntent(1),
  };

  late final Action<ActivateIntent> _activateAction =
      CallbackAction<ActivateIntent>(onInvoke: (_) {
    _activateFocused();
    return null;
  });

  late final Map<Type, Action<Intent>> _actions = <Type, Action<Intent>>{
    BackIntent: CallbackAction<BackIntent>(onInvoke: (_) {
      widget.navigatorKey.currentState?.maybePop();
      return null;
    }),
    NavigateIntent: CallbackAction<NavigateIntent>(onInvoke: (intent) {
      _moveFocus(intent.direction);
      return null;
    }),
    ActivateIntent: _activateAction,
  };

  StreamSubscription<NormalizedGamepadEvent>? _gamepadSub;
  Timer? _repeatTimer;
  TraversalDirection? _repeatDirection;
  final Map<int, List<double>> _sticks = {
    0: [0.0, 0.0],
    1: [0.0, 0.0],
  };
  int _activeStick = 0;

  @override
  void initState() {
    super.initState();
    _listenToGamepads();
  }

  Future<void> _listenToGamepads() async {
    if (widget.gamepadEvents != null) {
      _gamepadSub = widget.gamepadEvents!.listen(
        _onGamepadEvent,
        onError: (_) {},
      );
      return;
    }

    // Ask the plugin to notice gamepads that were already connected when the
    // app started. Missing plugins (tests/unsupported platforms) are ignored.
    try {
      final controllers = await Gamepads.list();
      for (final controller in controllers) {
        controller.dispose();
      }
    } catch (_) {
      // No gamepad support on this platform.
    }

    try {
      _gamepadSub = Gamepads.normalizedEvents.listen(
        _onGamepadEvent,
        onError: (_) {},
      );
    } catch (_) {
      // No gamepad support on this platform.
    }
  }

  @override
  void dispose() {
    _repeatTimer?.cancel();
    _gamepadSub?.cancel();
    super.dispose();
  }

  bool get _isEditingText {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return false;
    if (context.widget is EditableText) return true;
    return context.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_isEditingText) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }

    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      _dismissFocused();
      return KeyEventResult.handled;
    }
    TraversalDirection? direction;
    if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
      direction = TraversalDirection.up;
    } else if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.keyS) {
      direction = TraversalDirection.down;
    } else if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.keyA) {
      direction = TraversalDirection.left;
    } else if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyD) {
      direction = TraversalDirection.right;
    }
    if (direction == null) return KeyEventResult.ignored;
    _navigate(direction);
    return KeyEventResult.handled;
  }

  void _onGamepadEvent(NormalizedGamepadEvent event) {
    if (event.button != null) {
      _onButton(event.button!, event.value);
    } else if (event.axis != null) {
      _onAxis(event.axis!, event.value);
    }
  }

  void _onButton(GamepadButton button, double value) {
    final pressed = value != 0;
    switch (button) {
      case GamepadButton.dpadUp:
        _dpad(pressed, TraversalDirection.up);
      case GamepadButton.dpadDown:
        _dpad(pressed, TraversalDirection.down);
      case GamepadButton.dpadLeft:
        _dpad(pressed, TraversalDirection.left);
      case GamepadButton.dpadRight:
        _dpad(pressed, TraversalDirection.right);
      case GamepadButton.a:
        if (pressed) _activateFocused();
      case GamepadButton.b:
        if (pressed) _dismissFocused();
      case GamepadButton.leftBumper:
        if (pressed) _switchTab(-1);
      case GamepadButton.rightBumper:
        if (pressed) _switchTab(1);
      default:
        break;
    }
  }

  void _dpad(bool pressed, TraversalDirection direction) {
    if (!pressed) {
      if (_repeatDirection == direction) {
        _repeatTimer?.cancel();
        _repeatTimer = null;
        _repeatDirection = null;
      }
      return;
    }
    _repeatDirection = direction;
    _navigate(direction);
    _restartRepeat();
  }

  void _restartRepeat() {
    _repeatTimer?.cancel();
    _repeatTimer = Timer(const Duration(milliseconds: 350), () {
      _repeatTimer = Timer.periodic(const Duration(milliseconds: 160), (_) {
        final direction = _repeatDirection;
        if (direction != null) _navigate(direction);
      });
    });
  }

  void _onAxis(GamepadAxis axis, double value) {
    final int stick;
    final bool horizontal;
    switch (axis) {
      case GamepadAxis.leftStickX:
        stick = 0;
        horizontal = true;
      case GamepadAxis.leftStickY:
        stick = 0;
        horizontal = false;
      case GamepadAxis.rightStickX:
        stick = 1;
        horizontal = true;
      case GamepadAxis.rightStickY:
        stick = 1;
        horizontal = false;
      default:
        return;
    }

    final vector = _sticks[stick]!;
    if (horizontal) {
      vector[0] = value;
    } else {
      vector[1] = value;
    }

    final current = stick == _activeStick ? _repeatDirection : null;
    final direction = _stickDirection(vector, current);
    if (direction != null) {
      _activeStick = stick;
      if (direction != _repeatDirection) {
        _repeatDirection = direction;
        _navigate(direction);
        _restartRepeat();
      }
    } else if (stick == _activeStick) {
      _repeatDirection = null;
      _repeatTimer?.cancel();
      _repeatTimer = null;
    }
  }

  TraversalDirection? _stickDirection(
    List<double> vector,
    TraversalDirection? current,
  ) {
    final x = vector[0];
    final y = vector[1];
    final ax = x.abs();
    final ay = y.abs();
    // Require a clear push to start, then a smaller value to keep it going so
    // a stick resting around the edge does not stutter.
    final threshold = current == null ? 0.5 : 0.3;
    if (ax < threshold && ay < threshold) return null;
    if (ax >= ay) {
      if (x >= threshold) return TraversalDirection.right;
      if (x <= -threshold) return TraversalDirection.left;
    } else {
      if (y >= threshold) return TraversalDirection.up;
      if (y <= -threshold) return TraversalDirection.down;
    }
    if (x >= threshold) return TraversalDirection.right;
    if (x <= -threshold) return TraversalDirection.left;
    if (y >= threshold) return TraversalDirection.up;
    if (y <= -threshold) return TraversalDirection.down;
    return null;
  }

  void _navigate(TraversalDirection direction) {
    final focus = FocusManager.instance.primaryFocus;
    if (focus == null || focus.context == null || focus is FocusScopeNode) {
      _focusFirst(focus is FocusScopeNode ? focus : null);
      return;
    }
    Actions.maybeInvoke(focus.context!, NavigateIntent(direction));
  }

  void _moveFocus(TraversalDirection direction) {
    final focus = FocusManager.instance.primaryFocus;
    if (focus == null || focus.context == null) {
      _focusFirst();
      return;
    }
    if (focus is FocusScopeNode) {
      _focusFirst(focus);
      return;
    }
    focus.focusInDirection(direction);
  }

  bool _focusFirst([FocusScopeNode? scope]) {
    final targets = <FocusScopeNode>[
      if (scope != null) scope,
      if (scope == null) FocusManager.instance.rootScope,
      if (scope != null && scope != FocusManager.instance.rootScope)
        FocusManager.instance.rootScope,
    ];
    for (final target in targets) {
      for (final node in target.traversalDescendants) {
        if (node.canRequestFocus && node.context != null) {
          node.requestFocus();
          return true;
        }
      }
    }
    return false;
  }

  FocusNode? _firstFocusable(FocusScopeNode scope) {
    for (final node in scope.traversalDescendants) {
      if (node.canRequestFocus && node.context != null) return node;
    }
    return null;
  }

  BuildContext? _focusedContextOrFirst() {
    final focus = FocusManager.instance.primaryFocus;
    if (focus != null && focus.context != null && focus is! FocusScopeNode) {
      return focus.context;
    }
    final scope =
        focus is FocusScopeNode ? focus : FocusManager.instance.rootScope;
    final first = _firstFocusable(scope) ??
        _firstFocusable(FocusManager.instance.rootScope);
    if (first == null) return null;
    first.requestFocus();
    return first.context;
  }

  void _activateFocused() {
    final context = _focusedContextOrFirst();
    if (context == null) return;
    final action = Actions.maybeFind<ActivateIntent>(context);
    // If the focused widget has no activation action of its own, avoid
    // calling ourselves again.
    if (action == null || identical(action, _activateAction)) return;
    Actions.maybeInvoke(context, const ActivateIntent());
  }

  void _dismissFocused() {
    final focus = FocusManager.instance.primaryFocus;
    final context = focus?.context;
    if (focus != null && context != null && focus is! FocusScopeNode) {
      Actions.maybeInvoke(context, const BackIntent());
      return;
    }
    widget.navigatorKey.currentState?.maybePop();
  }

  void _switchTab(int step) {
    final context = _focusedContextOrFirst();
    if (context == null) return;
    Actions.maybeInvoke(context, SwitchTabIntent(step));
  }

  @override
  Widget build(BuildContext context) {
    // Keep this below MaterialApp's default shortcuts/actions so keys we do
    // not handle (Enter, Space, Tab, ...) still reach Flutter's defaults.
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKeyEvent,
      child: Shortcuts(
        shortcuts: _shortcuts,
        child: Actions(
          actions: _actions,
          child: widget.child,
        ),
      ),
    );
  }
}
