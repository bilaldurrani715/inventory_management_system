import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/animations/app_animations.dart';

/// Platform-adaptive and RTL-aware page route transitions.
class AnimatedPageTransition {
  AnimatedPageTransition._();

  static Route<dynamic> buildRoute(Widget page, RouteSettings settings) {
    if (AnimationPreferences.isMobile) {
      return MaterialPageRoute(
        settings: settings,
        builder: (_) => page,
      );
    }

    return PageRouteBuilder(
      settings: settings,
      transitionDuration: AppAnimations.pageTransitionDuration,
      reverseTransitionDuration: AppAnimations.normalDuration,
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        if (AnimationPreferences.shouldReduceMotion(context)) {
          return child;
        }

        final isRtl = Directionality.of(context) == TextDirection.rtl;
        final dx = isRtl ? -0.03 : 0.03;

        final curved = CurvedAnimation(
          parent: animation,
          curve: AppAnimations.entranceCurve,
          reverseCurve: AppAnimations.exitCurve,
        );

        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: Offset(dx, 0.0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
}
