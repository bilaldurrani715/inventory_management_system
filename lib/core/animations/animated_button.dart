import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/animations/app_animations.dart';

/// Platform-adaptive tactile wrapper for buttons and quick-action triggers.
///
/// - Desktop: smooth hover scale/lift (max 1.01) and press scale (0.98).
/// - Mobile: subtle press scale-down (0.97) on touch without delaying [onPressed].
class AnimatedPressButton extends StatefulWidget {
  final Widget child;
  final bool enabled;

  const AnimatedPressButton({
    super.key,
    required this.child,
    this.enabled = true,
  });

  @override
  State<AnimatedPressButton> createState() => _AnimatedPressButtonState();
}

class _AnimatedPressButtonState extends State<AnimatedPressButton> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || AnimationPreferences.shouldReduceMotion(context)) {
      return widget.child;
    }

    final isDesktop = AnimationPreferences.isDesktop;
    final double targetScale = _pressed
        ? (isDesktop ? 0.985 : 0.97)
        : (_hovered && isDesktop ? 1.01 : 1.0);

    return MouseRegion(
      onEnter: isDesktop ? (_) => setState(() => _hovered = true) : null,
      onExit: isDesktop
          ? (_) => setState(() {
                _hovered = false;
                _pressed = false;
              })
          : null,
      child: Listener(
        onPointerDown: (_) => setState(() => _pressed = true),
        onPointerUp: (_) => setState(() => _pressed = false),
        onPointerCancel: (_) => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: targetScale,
          duration: AppAnimations.pressDuration,
          curve: AppAnimations.interactionCurve,
          child: widget.child,
        ),
      ),
    );
  }
}
