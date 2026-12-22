import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

/// Platform & accessibility preferences for the application animation system.
class AnimationPreferences {
  AnimationPreferences._();

  /// Global runtime toggle (can be disabled in tests or low-power mode).
  static bool enabled = true;

  /// True on Windows, macOS, and Linux desktop targets.
  static bool get isDesktop {
    if (kIsWeb) return false;
    return Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  }

  /// True on Android and iOS mobile targets.
  static bool get isMobile => !isDesktop;

  /// Respects OS / Flutter accessibility reduced-motion settings.
  static bool shouldReduceMotion(BuildContext context) {
    if (!enabled) return true;
    final mediaQuery = MediaQuery.maybeOf(context);
    return mediaQuery?.disableAnimations ?? false;
  }

  /// Returns [normal] when motion is allowed, or [Duration.zero] when reduced.
  static Duration effectiveDuration(BuildContext context, Duration normal) {
    return shouldReduceMotion(context) ? Duration.zero : normal;
  }
}
