import 'package:animego/ui/widget/FocusOutline.dart';
import 'package:material_ui/material_ui.dart';

/// The row of episode ranges shown above the episode list. The currently
/// selected range is underlined.
class EpisodeSectionChips extends StatelessWidget {
  const EpisodeSectionChips({
    Key? key,
    required this.labels,
    required this.selectedIndex,
    required this.enabled,
    required this.onTap,
    this.alignment = WrapAlignment.center,
  }) : super(key: key);

  final List<String> labels;
  final int? selectedIndex;
  final bool enabled;
  final ValueChanged<int> onTap;
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: alignment,
      children: [
        for (var i = 0; i < labels.length; i++)
          Padding(
            padding: const EdgeInsets.all(2),
            child: FocusOutline(
              borderRadius: 6,
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: enabled ? () => onTap(i) : null,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      decoration: selectedIndex == i
                          ? TextDecoration.underline
                          : TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
