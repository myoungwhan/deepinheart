import 'package:deepinheart/services/locale_currency.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

class RevenueFormatters {
  RevenueFormatters._();

  static String formatCoins(int value) {
    return NumberFormat('#,###').format(value);
  }

  /// Locale money for coin-rate estimates: Korean → ₩ / 원; English → $.
  static String formatKrw(num value) => formatMoney(value);

  static String formatMoney(num value) {
    if (LocaleCurrency.isUsdLocale) {
      final formatted = NumberFormat('#,##0.00').format(value.toDouble());
      return '\$$formatted';
    }
    return formatSettlementKrw(value);
  }

  /// Stored withdrawal / settlement amounts are always KRW (bank payouts).
  static String formatSettlementKrw(num value) {
    final formatted = NumberFormat('#,###').format(value.round());
    if (Get.locale?.languageCode == 'ko') {
      return '$formatted원';
    }
    return '₩$formatted';
  }

  static String formatCoinsWithLabel(int value, String coinsLabel) {
    return '${formatCoins(value)} $coinsLabel';
  }

  static String formatDatePicker(DateTime? date) {
    if (date == null) return '-/-/-';
    return DateFormat('yyyy-MM-dd').format(date);
  }

  static String formatHistoryDate(String date) {
    if (date.isEmpty) return '-';
    try {
      // Split components to avoid UTC→local timezone shift from DateTime.parse.
      final parts = date.split('-');
      if (parts.length == 3) {
        final year = int.parse(parts[0]);
        final month = int.parse(parts[1]);
        final day = int.parse(parts[2]);
        return DateFormat('yyyy.MM.dd').format(DateTime(year, month, day));
      }
      return date;
    } catch (_) {
      return date;
    }
  }

  static int? parseCoins(String text) {
    final cleaned = text.replaceAll(RegExp(r'[, ]'), '').trim();
    if (cleaned.isEmpty) return null;
    return int.tryParse(cleaned);
  }
}
