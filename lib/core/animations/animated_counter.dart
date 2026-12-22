import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/animations/app_animations.dart';
import 'package:inventory_management_system/core/utils/currency_formatter.dart';

/// Smoothly animates numerical and financial values (e.g. Rs 0 -> Rs 256,412.50).
///
/// Preserves Pakistani Rupee formatting, decimals, negative values, and
/// avoids restarting on unrelated parent rebuilds.
class AnimatedCounter extends StatefulWidget {
  final num? value;
  final bool isCurrency;
  final String currencySymbol;
  final bool forceDecimals;
  final bool masked;
  final String maskedText;
  final TextStyle? style;
  final Duration duration;
  final int? maxLines;
  final TextOverflow? overflow;

  const AnimatedCounter({
    super.key,
    required this.value,
    this.isCurrency = true,
    this.currencySymbol = 'Rs ',
    this.forceDecimals = false,
    this.masked = false,
    this.maskedText = 'Rs ****',
    this.style,
    this.duration = AppAnimations.counterDuration,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
  });

  @override
  State<AnimatedCounter> createState() => _AnimatedCounterState();
}

class _AnimatedCounterState extends State<AnimatedCounter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _animation;
  double _currentEnd = 0.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _currentEnd = (widget.value ?? 0).toDouble();
    _animation = Tween<double>(begin: 0.0, end: _currentEnd).animate(
      CurvedAnimation(parent: _controller, curve: AppAnimations.entranceCurve),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AnimationPreferences.shouldReduceMotion(context)) {
      _controller.value = 1.0;
    } else if (!_controller.isAnimating && _controller.value == 0.0) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedCounter oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newTarget = (widget.value ?? 0).toDouble();
    if ((newTarget - _currentEnd).abs() > 0.0001) {
      final startVal = _animation.value;
      _currentEnd = newTarget;
      _animation = Tween<double>(begin: startVal, end: newTarget).animate(
        CurvedAnimation(parent: _controller, curve: AppAnimations.entranceCurve),
      );
      if (AnimationPreferences.shouldReduceMotion(context)) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatValue(double val) {
    if (!widget.isCurrency) {
      final rounded = val.round();
      return CurrencyFormatter.format(rounded, showSymbol: false);
    }
    if (val < 0) {
      final absFormatted = CurrencyFormatter.format(
        val.abs(),
        showSymbol: false,
        forceDecimals: widget.forceDecimals,
      );
      return '-${widget.currencySymbol}$absFormatted';
    }
    return CurrencyFormatter.format(
      val,
      showSymbol: true,
      symbol: widget.currencySymbol,
      forceDecimals: widget.forceDecimals,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.masked) {
      return Text(
        widget.maskedText,
        maxLines: widget.maxLines,
        overflow: widget.overflow,
        style: widget.style,
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Text(
          _formatValue(_animation.value),
          maxLines: widget.maxLines,
          overflow: widget.overflow,
          style: widget.style,
        );
      },
    );
  }
}
