import 'package:material_ui/material_ui.dart';

/// Draws a clear ring around [child] while it or any descendant has focus.
///
/// The ring sits just outside the child and uses a high-contrast colour
/// (white on dark themes, dark on light themes) so it stands out over coloured
/// buttons. The wrapper itself is not focusable; the child keeps its own focus
/// node and traversal order.
class FocusOutline extends StatefulWidget {
  const FocusOutline({
    Key? key,
    required this.child,
    this.borderRadius = 12,
    this.width = 3,
    this.color,
  }) : super(key: key);

  final Widget child;
  final double borderRadius;
  final double width;
  final Color? color;

  @override
  State<FocusOutline> createState() => _FocusOutlineState();
}

class _FocusOutlineState extends State<FocusOutline> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = widget.color ?? scheme.onSurface;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (focused != _focused) setState(() => _focused = focused);
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          widget.child,
          if (_focused)
            Positioned.fill(
              left: -widget.width,
              top: -widget.width,
              right: -widget.width,
              bottom: -widget.width,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      widget.borderRadius + widget.width,
                    ),
                    border: Border.all(color: color, width: widget.width),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
