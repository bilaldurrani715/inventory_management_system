import 'package:flutter/material.dart';
import 'package:inventory_management_system/core/animations/app_animations.dart';

/// Platform-adaptive modal sheet:
/// - Mobile: smooth slide-up bottom sheet preserving drag-to-dismiss.
/// - Desktop: centered Fade + Scale dialog presentation.
Future<T?> showAnimatedBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool enableDrag = true,
  double desktopMaxWidth = 540,
}) {
  if (AnimationPreferences.isDesktop) {
    return showAnimatedDialog<T>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: desktopMaxWidth),
          child: builder(ctx),
        ),
      ),
    );
  }

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    enableDrag: enableDrag,
    sheetAnimationStyle: AnimationStyle(
      duration: AnimationPreferences.effectiveDuration(
        context,
        AppAnimations.bottomSheetDuration,
      ),
      reverseDuration: AnimationPreferences.effectiveDuration(
        context,
        AppAnimations.normalDuration,
      ),
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: builder,
  );
}
