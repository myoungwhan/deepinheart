import 'dart:math' as math;

import 'package:deepinheart/Controller/Model/user_model.dart';

abstract final class CoinBalanceHelper {
  static int availableCoins(UserModel? userModel) {
    final coins = userModel?.data.coins;
    if (coins == null) return 0;
    return math.max(0, coins);
  }

  /// Soft gate before booking a reservation. Matches backend:
  /// `user.coins >= method_coins * 10` (no coins deducted at book).
  static int bookingMinimumCoins(int methodCoinsPerMinute) {
    return math.max(0, methodCoinsPerMinute) * 10;
  }

  /// @Deprecated Use [bookingMinimumCoins] — booking no longer holds 30 minutes.
  static int bookingHoldCoinsPer30Min(int methodCoinsPerMinute) {
    return bookingMinimumCoins(methodCoinsPerMinute);
  }

  /// Minimum required coins to start consult-now.
  static int consultNowMinimumCoins(int methodCoinsPerMinute) {
    return math.max(1, math.max(0, methodCoinsPerMinute));
  }

  static bool hasEnoughCoins({
    required int available,
    required int required,
  }) {
    return available >= math.max(0, required);
  }

  /// Whether this appointment type bills live (hangup settle via update-time).
  static bool shouldBillSessionLive(String? appointmentType) {
    final type = (appointmentType ?? '').toLowerCase();
    return type == 'consult_now' || type == 'appointment';
  }
}
