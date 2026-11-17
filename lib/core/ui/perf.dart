/// Performance tier. "Lite" turns off GPU-heavy effects (blur, glows,
/// decorative patterns, continuous animations) so budget phones stay at a
/// smooth frame rate and use less battery.
class Perf {
  const Perf._();

  /// Detected at startup from the device (RAM, CPU cores, Android low-RAM flag).
  static bool detectedLowEnd = false;

  /// 0 = automatic, 1 = always Lite, 2 = always full effects.
  static int mode = 0;

  static bool get lite => mode == 1 || (mode == 0 && detectedLowEnd);

  /// < 3.5 GB RAM, <= 4 cores, Android 8-9, or Android's own low-RAM flag.
  static bool classify({required bool lowRam, required int totalMemMb, required int cores, required int sdk}) =>
      lowRam || (totalMemMb > 0 && totalMemMb < 3500) || cores <= 4 || sdk < 29;
}
