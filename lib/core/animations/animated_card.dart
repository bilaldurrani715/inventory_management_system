import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/animations/app_animations.dart';

/// Plays a one-time staggered Fade + Vertical Slide Up entrance animation.
///
/// Does not replay when the parent widget rebuilds with updated state.
class AnimatedEntranceCard extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration duration;
  final double slideOffsetY;

  const AnimatedEntranceCard({
    super.key,
    required this.child,
    this.index = 0,
    this.duration = AppAnimations.cardEntranceDuration,
    this.slideOffsetY = 14.0,
  });

  @override
  State<AnimatedEntranceCard> createState() => _AnimatedEntranceCardState();
}

class _AnimatedEntranceCardState extends State<AnimatedEntranceCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    final curved = CurvedAnimation(
      parent: _controller,
      curve: AppAnimations.entranceCurve,
    );
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
    _slide = Tween<Offset>(
      begin: Offset(0, widget.slideOffsetY),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (AnimationPreferences.shouldReduceMotion(context)) {
      _controller.value = 1.0;
      return;
    }

    final delay = AppAnimations.staggerForIndex(widget.index);
    if (delay == Duration.zero) {
      _controller.forward();
    } else {
      Future.delayed(delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        if (_controller.value == 1.0) return child!;
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(
            offset: _slide.value,
            child: child,
          ),
        );
      },
    );
  }
}

/// Platform-adaptive interactive card wrapper:
/// - Desktop: subtle hover elevation, border/shadow transition, and max 1.01 scale.
/// - Mobile: Material ripple without hover effects.
class AnimatedInteractiveCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final double? width;
  final double? height;
  final Color? color;

  const AnimatedInteractiveCard({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(14)),
    this.margin,
    this.padding,
    this.width,
    this.height,
    this.color,
  });

  @override
  State<AnimatedInteractiveCard> createState() => _AnimatedInteractiveCardState();
}

class _AnimatedInteractiveCardState extends State<AnimatedInteractiveCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AnimationPreferences.shouldReduceMotion(context);
    final isDesktop = AnimationPreferences.isDesktop;
    final bg = widget.color ?? Theme.of(context).cardColor;

    final inner = Container(
      width: widget.width,
      height: widget.height,
      padding: widget.padding,
      child: widget.child,
    );

    final interactive = widget.onTap != null
        ? Material(
            color: Colors.transparent,
            borderRadius: widget.borderRadius,
            child: InkWell(
              borderRadius: widget.borderRadius,
              onTap: widget.onTap,
              child: inner,
            ),
          )
        : inner;

    if (!isDesktop || reduceMotion) {
      return Card(
        margin: widget.margin ?? EdgeInsets.zero,
        color: bg,
        shape: RoundedRectangleBorder(borderRadius: widget.borderRadius),
        child: interactive,
      );
    }

    return MouseRegion(
      cursor: widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: AppAnimations.hoverDuration,
        curve: AppAnimations.interactionCurve,
        margin: widget.margin ?? EdgeInsets.zero,
        transform: _hovered
            ? Matrix4.diagonal3Values(1.01, 1.01, 1.0)
            : Matrix4.identity(),
        transformAlignment: Alignment.center,
        decoration: BoxDecoration(
          color: _hovered
              ? Color.alphaBlend(
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.02),
                  bg,
                )
              : bg,
          borderRadius: widget.borderRadius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: _hovered ? 0.09 : 0.04),
              blurRadius: _hovered ? 14 : 6,
              offset: Offset(0, _hovered ? 5 : 2),
            ),
          ],
        ),
        child: interactive,
      ),
    );
  }
}
