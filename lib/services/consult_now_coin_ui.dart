/// Local consult_now balance preview using ceil-minute buckets.
///
/// Matches backend `updateTime`:
/// billableMinutes = max(1, ceil(seconds / 60)) — min 1 minute (anti-spam).
/// Server `updateTime` remains the source of truth at hangup.
class ConsultNowCoinUi {
  /// Billable minutes: max(1, ceil(elapsedSeconds / 60)).
  static int minutesCharged(int elapsedSeconds) {
    final s = elapsedSeconds < 0 ? 0 : elapsedSeconds;
    if (s <= 0) return 1;
    final minutes = (s / 60).ceil();
    return minutes < 1 ? 1 : minutes;
  }

  static double coinsLeft({
    required num initialCoins,
    required num coinsPerMinute,
    required int elapsedSeconds,
  }) {
    final charged = minutesCharged(elapsedSeconds) * coinsPerMinute.toDouble();
    final left = initialCoins.toDouble() - charged;
    return left < 0 ? 0 : left;
  }

  static int estimatedMinutesLeft(double coinsLeft, num coinsPerMinute) {
    if (coinsLeft <= 0 || coinsPerMinute <= 0) return 0;
    return (coinsLeft / coinsPerMinute.toDouble()).floor();
  }
}
