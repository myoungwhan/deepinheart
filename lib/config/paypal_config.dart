/// PayPal / Stripe payment configuration.
///
/// PayPal Client ID, Secret, and sandbox mode are loaded from the admin API
/// (`/payment-config`) at runtime. Hardcoded values below are fallbacks only
/// until the API responds.
class PaymentConfig {
  // ==================== PayPal (runtime from admin; fallbacks) ====================
  static String _paypalClientId = '';
  static String _paypalSecretKey = '';
  static bool _paypalSandboxMode = true;
  static bool _paypalCredentialsValid = true;
  static bool _paypalConfigLoaded = false;

  static String get paypalClientId => _paypalClientId;
  static String get paypalSecretKey => _paypalSecretKey;
  static bool get paypalSandboxMode => _paypalSandboxMode;
  static bool get paypalConfigLoaded => _paypalConfigLoaded;
  static bool get hasPayPalCredentials =>
      _paypalClientId.isNotEmpty && _paypalSecretKey.isNotEmpty;

  /// False when the server confirmed PayPal rejects the saved keys.
  static bool get paypalCredentialsValid => _paypalCredentialsValid;

  /// Apply credentials returned by authenticated `/payment-config`.
  /// [sandbox] is the environment the server verified the keys against.
  static void applyFromApi({
    required String clientId,
    required String secret,
    required bool sandbox,
    bool credentialsValid = true,
  }) {
    _paypalClientId = clientId.trim();
    _paypalSecretKey = secret.trim();
    _paypalSandboxMode = sandbox;
    _paypalCredentialsValid = credentialsValid;
    _paypalConfigLoaded = true;
  }

  static const String paypalReturnURL =
      'https://sprawberry.ktechclans.com/return';
  static const String paypalCancelURL =
      'https://sprawberry.ktechclans.com/cancel';

  // ==================== Stripe Configuration ====================
  static const String stripePublishableKey =
      "pk_test_51Rqgc3QGTy9gtb153mEJL92Vkz6N1GmozRwrEkOagS2hNAMY1RJ1GODitqKX3EvaTANo4p12CBl5BMBCE4S41aJd00ZHaD4hvR";

  static const String stripeSecretKey =
      "sk_test_51Rqgc3QGTy9gtb15BsZFshL0hv8D4sDnaNlUrC4zJM9mKp7bu51MKi1fK06co78XEasnoR7IfiUiuQrm4cTxwpas00JOoDqpGT";

  // ==================== Currency Configuration ====================
  static const String paypalCurrency = "USD";
  static const String stripeCurrency = "krw";
  static const String localCurrency = "KRW";
}

/// Backward compatibility alias — reads runtime PayPal values from [PaymentConfig].
class PayPalConfig {
  static String get clientId => PaymentConfig.paypalClientId;
  static String get secretKey => PaymentConfig.paypalSecretKey;
  static const String PayPalReturnURL = PaymentConfig.paypalReturnURL;
  static const String PayPalCancelURL = PaymentConfig.paypalCancelURL;
  static bool get sandboxMode => PaymentConfig.paypalSandboxMode;
  static const String paypalCurrency = PaymentConfig.paypalCurrency;
  static const String localCurrency = PaymentConfig.localCurrency;
}
