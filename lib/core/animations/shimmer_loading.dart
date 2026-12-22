import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/animations/app_animations.dart';

/// Lightweight gradient shimmer effect for loading skeletons.
class ShimmerLoading extends StatefulWidget {
  final Widget child;
  final Color baseColor;
  final Color highlightColor;

  const ShimmerLoading({
    super.key,
    required this.child,
    this.baseColor = const Color(0xFFE6EAF2),
    this.highlightColor = const Color(0xFFF5F7FB),
  });

  @override
  State<ShimmerLoading> createState() => _ShimmerLoadingState();
}

class _ShimmerLoadingState extends State<ShimmerLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppAnimations.shimmerDuration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AnimationPreferences.shouldReduceMotion(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AnimationPreferences.shouldReduceMotion(context)) {
      return widget.child;
    }

    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final slide = _controller.value * 2.0 - 1.0;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(-1.0 + slide, -0.2),
              end: Alignment(1.0 + slide, 0.2),
              colors: [
                widget.baseColor,
                widget.highlightColor,
                widget.baseColor,
              ],
              stops: const [0.1, 0.5, 0.9],
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}

/// Rectangular skeleton placeholder block.
class ShimmerBox extends StatelessWidget {
  final double? width;
  final double height;
  final BorderRadius borderRadius;

  const ShimmerBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE6EAF2),
        borderRadius: borderRadius,
      ),
    );
  }
}

/// Dashboard skeleton matching the stat cards, period cards, and list layout.
class DashboardShimmerSkeleton extends StatelessWidget {
  final bool isMobile;

  const DashboardShimmerSkeleton({super.key, this.isMobile = false});

  @override
  Widget build(BuildContext context) {
    return ShimmerLoading(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ShimmerBox(width: 220, height: 28),
            const SizedBox(height: 8),
            const ShimmerBox(width: 140, height: 14),
            const SizedBox(height: 24),
            GridView.count(
              crossAxisCount: isMobile ? 2 : 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: isMobile ? 1.2 : 1.7,
              children: List.generate(
                isMobile ? 6 : 4,
                (_) => const ShimmerBox(
                  height: 110,
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
              ),
            ),
            const SizedBox(height: 24),
            const ShimmerBox(height: 54, borderRadius: BorderRadius.all(Radius.circular(12))),
            const SizedBox(height: 24),
            ...List.generate(
              4,
              (_) => const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: ShimmerBox(
                  height: 64,
                  borderRadius: BorderRadius.all(Radius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Reusable list/table skeleton for Parties, Products, Transactions, etc.
class ListShimmerSkeleton extends StatelessWidget {
  final int itemCount;
  final double itemHeight;

  const ListShimmerSkeleton({
    super.key,
    this.itemCount = 6,
    this.itemHeight = 64,
  });

  @override
  Widget build(BuildContext context) {
    return ShimmerLoading(
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => ShimmerBox(
          height: itemHeight,
          borderRadius: const BorderRadius.all(Radius.circular(12)),
        ),
      ),
    );
  }
}
