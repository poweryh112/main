/// Detects a deliberate long blink from successive eye-open probabilities.
class BlinkDetector {
  BlinkDetector({
    this.closeThreshold = 0.3,
    this.openThreshold = 0.6,
    this.minLongMs = 700,
    this.maxLongMs = 3000,
  });

  final double closeThreshold;
  final double openThreshold;
  final int minLongMs;
  final int maxLongMs;

  DateTime? _closedAt;

  bool addSample(double openProbability, DateTime now) {
    if (_closedAt == null && openProbability < closeThreshold) {
      _closedAt = now;
      return false;
    }

    final startedAt = _closedAt;
    if (startedAt != null && openProbability > openThreshold) {
      _closedAt = null;
      final duration = now.difference(startedAt).inMilliseconds;
      return duration >= minLongMs && duration <= maxLongMs;
    }

    return false;
  }

  void reset() => _closedAt = null;
}
