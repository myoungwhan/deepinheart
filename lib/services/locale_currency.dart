import 'package:deepinheart/Controller/locale_controller.dart';

/// App language drives display currency and checkout gateway.
/// Korean → KRW + PayApp; English → USD + PayPal.
class LocaleCurrency {
  LocaleCurrency._();

  static bool get isUsdLocale =>
      LocalizationService.getApiLanguageCode() == 'en';

  static String get currencyCode => isUsdLocale ? 'USD' : 'KRW';

  static String get symbol => isUsdLocale ? '\$' : '₩';

  /// Allowed payment methods for the current language (admin enable still applies).
  static List<String> get localePaymentMethods =>
      isUsdLocale ? const ['paypal'] : const ['payapp'];
}
