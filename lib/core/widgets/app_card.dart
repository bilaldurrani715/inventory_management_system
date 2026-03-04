import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double? width;
  final double? height;
  final EdgeInsetsGeometry margin;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.width,
    this.height,
    this.margin = const EdgeInsets.all(0)
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Container(
        margin: margin,
        width: width,
        height: height,
        padding: padding,
        child: child,
      ),
    );
  }
}