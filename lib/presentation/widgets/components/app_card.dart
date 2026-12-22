import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/animations/animated_card.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry margin;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(10),
    this.width,
    this.height,
    this.margin = const EdgeInsets.all(0),
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedInteractiveCard(
      margin: margin,
      width: width,
      height: height,
      padding: padding,
      child: child,
    );
  }
}
