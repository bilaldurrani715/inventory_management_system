import 'package:flutter/animation.dart';

export 'animated_bottom_sheet.dart';
export 'animated_button.dart';
export 'animated_card.dart';
export 'animated_counter.dart';
export 'animated_dialog.dart';
export 'animated_list_item.dart';
export 'animated_page_transition.dart';
export 'animation_preferences.dart';
export 'shimmer_loading.dart';

/// Centralized animation durations, curves, and stagger constants.
class AppAnimations {
  AppAnimations._();

  // Durations
  static const Duration hoverDuration = Duration(milliseconds: 150);
  static const Duration pressDuration = Duration(milliseconds: 150);
  static const Duration normalDuration = Duration(milliseconds: 250);
  static const Duration pageTransitionDuration = Duration(milliseconds: 300);
  static const Duration cardEntranceDuration = Duration(milliseconds: 450);
  static const Duration counterDuration = Duration(milliseconds: 1000);
  static const Duration dialogDuration = Duration(milliseconds: 250);
  static const Duration bottomSheetDuration = Duration(milliseconds: 280);
  static const Duration shimmerDuration = Duration(milliseconds: 1350);

  // Stagger
  static const Duration staggerDelay = Duration(milliseconds: 70);
  static const int maxStaggerItems = 8;

  // Curves
  static const Curve entranceCurve = Curves.easeOutCubic;
  static const Curve interactionCurve = Curves.easeOutCubic;
  static const Curve exitCurve = Curves.easeInCubic;

  /// Computes a capped stagger delay for index [index] to prevent long waits.
  static Duration staggerForIndex(int index) {
    final capped = index < 0 ? 0 : (index > maxStaggerItems ? maxStaggerItems : index);
    return staggerDelay * capped;
  }
}
