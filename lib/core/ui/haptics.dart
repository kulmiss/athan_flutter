import 'package:flutter/services.dart';

/// Haptics via Flutter's built-in HapticFeedback (no plugin, no VIBRATE
/// round-trips). The unmaintained `flutter_vibrate` package is not needed:
/// these map to the system's tuned haptic primitives on every Android version.
class Haptics {
  const Haptics._();

  static bool enabled = true;

  static void tap() {
    if (enabled) HapticFeedback.selectionClick();
  }

  static void light() {
    if (enabled) HapticFeedback.lightImpact();
  }

  static void success() {
    if (enabled) HapticFeedback.mediumImpact();
  }

  /// Strong confirmation, e.g. when the compass aligns with the Qibla.
  static void lock() {
    if (enabled) HapticFeedback.heavyImpact();
  }
}
