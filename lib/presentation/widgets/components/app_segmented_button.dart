import 'package:flutter/material.dart';

class AppSegmentedButton<T> extends StatelessWidget {
  final Set<T> selected;
  final List<ButtonSegment<T>> segments;
  final ValueChanged<T> onSelectionChanged;

  const AppSegmentedButton({
    super.key,
    required this.selected,
    required this.segments,
    required this.onSelectionChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SegmentedButton<T>(
      segments: segments,
      selected: selected,
      showSelectedIcon: false,
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: 14),
        ),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return theme.colorScheme.primary;
          }
          return theme.colorScheme.surface;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return theme.colorScheme.onPrimary;
          }
          return theme.colorScheme.onSurface;
        }),
        side: WidgetStatePropertyAll(
          BorderSide(color: theme.colorScheme.primary),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      onSelectionChanged: (newSelection) {
        onSelectionChanged(newSelection.first);
      },
    );
  }
}
