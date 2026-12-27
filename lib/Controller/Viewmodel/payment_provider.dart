import 'dart:convert';
import 'package:deepinheart/Controller/Viewmodel/api_client.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/Controller/locale_controller.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/config/paypal_config.dart' as paypal_cfg;
import 'package:deepinheart/config/payment_config.dart' as payment_env;
import 'package:deepinheart/screens/counselor/views/dialogs/message_alert_dialog.dart';
import 'package:deepinheart/screens/mypage/coins/coin_hostory_screen.dart';
import 'package:deepinheart/screens/mypage/coins/payapp_checkout_screen.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_paypal_payment/flutter_paypal_payment.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:portone_flutter_v2/portone_flutter_v2.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PaymentProvider extends ChangeNotifier {
  final ApiClient _apiClient = ApiClient();
  bool _isProcessing = false;
  String? _lastTransactionId;

  // Coin packages data
  List<dynamic>? _coinPackages;
  Map<String, dynamic>? _basicPackage;
  Map<String, dynamic>? _customPackage;
  bool _isLoadingPackages = false;
  bool _packagesLoaded = false;

  bool get isProcessing => _isProcessing;
  String? get lastTransactionId => _lastTransactionId;

  // Coin packages getters
  List<dynamic>? get coinPackages => _coinPackages;
  Map<String, dynamic>? get basicPackage => _basicPackage;
  Map<String, dynamic>? get customPackage => _customPackage;
  bool get isLoadingPackages => _isLoadingPackages;
  bool get packagesLoaded => _packagesLoaded;

  /// Initialize PayPal payment (USD). Credentials come from admin via `/payment-config`.
  Future<void> initiatePayPalPayment({
    required BuildContext context,
    required double amount,
    required int coins,
    required String currency,
    required String coupon_banner_id,
    double? coinRechargeOriginalAmount,
    String? coinSubtotalForRecharge,
    String? advertiseBannerIdForRecharge,
  }) async {
    // Always refetch so admin key / sandbox fixes apply without an app restart.
    await ensurePayPalConfig(forceRefresh: true);
    if (!context.mounted) return;
    if (!paypal_cfg.PaymentConfig.hasPayPalCredentials) {
      _showErrorDialog(
        context,
        'PayPal is not configured yet. Please contact support.'.tr,
      );
      return;
    }
    if (!paypal_cfg.PaymentConfig.paypalCredentialsValid) {
      _showErrorDialog(context, 'paypal_unavailable_message'.tr);
      return;
    }

    final String paypalAmount = amount.toStringAsFixed(2);

    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (BuildContext context) => PaypalCheckoutView(
              sandboxMode: paypal_cfg.PayPalConfig.sandboxMode,
              clientId: paypal_cfg.PayPalConfig.clientId,
              secretKey: paypal_cfg.PayPalConfig.secretKey,
              transactions: [
                {
                  "amount": {
                    "total": paypalAmount,
                    "currency": paypal_cfg.PayPalConfig.paypalCurrency,
                    "details": {
                      "subtotal": paypalAmount,
                      "shipping": '0',
                      "shipping_discount": 0,
                    },
                  },
                  "description": "Coin Recharge - $coins coins",
                  "item_list": {
                    "items": [
                      {
                        "name": "Coins",
                        "quantity": 1,
                        "price": paypalAmount,
                        "currency": paypal_cfg.PayPalConfig.paypalCurrency,
                      },
                    ],
                  },
                },
              ],
              note: "Contact us for any questions on your order.",
              onSuccess: (Map params) async {
                debugPrint("PayPal Payment Success: $params");
                // The package wraps PayPal's execute response in params['data'].
                final paypalData = params['data'] is Map ? params['data'] as Map : const {};
                final payerInfo =
                    (paypalData['payer'] is Map &&
                            (paypalData['payer'] as Map)['payer_info'] is Map)
                        ? (paypalData['payer'] as Map)['payer_info'] as Map
                        : const {};
                final paypalPaymentId =
                    (paypalData['id'] ?? params['paymentId'] ?? '').toString();
                final trimmedMeta = <String, dynamic>{
                  'paypal_payment_id': paypalPaymentId,
                  'payer_id': payerInfo['payer_id'] ?? params['payerID'],
                  'state': paypalData['state'],
                  'amount': amount.toStringAsFixed(2),
                  'currency': 'USD',
                };
                await _handlePaymentSuccess(
                  context: context,
                  paymentMethod: 'paypal',
                  transactionId:
                      paypalPaymentId.isNotEmpty
                          ? paypalPaymentId
                          : DateTime.now().millisecondsSinceEpoch.toString(),
                  amount: amount,
                  coinRechargeOriginalAmount: coinRechargeOriginalAmount,
                  coinSubtotalForRecharge: coinSubtotalForRecharge,
                  advertiseBannerIdForRecharge: advertiseBannerIdForRecharge,
                  coins: coins,
                  currency: 'USD',
                  paymentParams: trimmedMeta,
                  coupon_banner_id: coupon_banner_id,
                  closeCheckoutOnSuccess: true,
                );
              },
              onError: (error) {
                debugPrint("PayPal Payment Error: $error");
                _handlePaymentError(context, error.toString());
              },
              onCancel: () {
                debugPrint("PayPal Payment Cancelled");
                _handlePaymentCancelled(context);
              },
            ),
      ),
    );
  }

  /// Load PayPal Client ID / Secret / sandbox from the authenticated API.
  Future<void> ensurePayPalConfig({bool forceRefresh = false}) async {
    if (paypal_cfg.PaymentConfig.paypalConfigLoaded && !forceRefresh) {
      return;
    }
    try {
      final token = await _apiClient.getToken();
      final response = await http.get(
        Uri.parse('${ApiEndPoints.BASE_URL}payment-config'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
      if (response.statusCode != 200) {
        debugPrint('PayPal config request failed: HTTP ${response.statusCode}');
        return;
      }
      final body = jsonDecode(response.body);
      if (body['success'] != true || body['data'] == null) return;
      final data = body['data'] as Map<String, dynamic>;
      debugPrint(
        'PayPal config: sandbox=${data['paypal_sandbox']} '
        'credentials_valid=${data['paypal_credentials_valid']} '
        'client_id_len=${data['paypal_client_id']?.toString().trim().length ?? 0} '
        'secret_len=${data['paypal_secret']?.toString().trim().length ?? 0}',
      );
      paypal_cfg.PaymentConfig.applyFromApi(
        clientId: data['paypal_client_id']?.toString() ?? '',
        secret: data['paypal_secret']?.toString() ?? '',
        sandbox: data['paypal_sandbox'] == true || data['paypal_sandbox'] == 1,
        credentialsValid:
            data['paypal_credentials_valid'] != false &&
            data['paypal_credentials_valid'] != 0,
      );
    } catch (e) {
      debugPrint('Failed to load payment config: $e');
    }
  }

  /// Handle successful payment.
  /// [closeCheckoutOnSuccess]: PayPal WebView never pops itself after execute,
  /// so close it before showing the success dialog.
  Future<void> _handlePaymentSuccess({
    required BuildContext context,
    required String transactionId,
    required double amount,
    double? coinRechargeOriginalAmount,
    String? coinSubtotalForRecharge,
    String? advertiseBannerIdForRecharge,
    required int coins,
    required String currency,
    required Map paymentParams,
    required String paymentMethod,
    required String? coupon_banner_id,
    bool closeCheckoutOnSuccess = false,
  }) async {
    try {
      _isProcessing = true;
      notifyListeners();

      final rechargeAmount = coinRechargeOriginalAmount ?? amount;

      // Call the coin recharge API
      final response = await _rechargeCoins(
        transactionId: transactionId,
        amount: rechargeAmount.toString(),
        currency: currency,
        paymentMethod: paymentMethod,
        status: 'success',
        meta: paymentParams,
        coins: coins.toString(),
        coupon_banner_id: coupon_banner_id ?? '',
        coinSubtotal: coinSubtotalForRecharge,
        advertiseBannerId: advertiseBannerIdForRecharge,
      );

      _isProcessing = false;
      _lastTransactionId = transactionId;
      notifyListeners();

      if (response['success'] == true) {
        // Immediately update coins in UI for instant feedback
        _updateCoinsImmediately(context, coins);

        // Automatically refresh user data to update coins
        await _refreshUserData(context);

        // Refresh My Coupons tabs after a discounted recharge
        if (coupon_banner_id != null && coupon_banner_id.isNotEmpty) {
          await context.read<UserViewModel>().fetchRegisteredCoupons();
        }

        if (closeCheckoutOnSuccess) {
          Get.back();
        }
        _showSuccessDialog(context, coins, amount, currency: currency);
      } else if (response['pending'] == true) {
        // Money was taken but the server could not confirm yet; retried later.
        Get.back();
        _showErrorDialog(context, 'paypal_recharge_pending'.tr);
      } else {
        // Show error dialog
        Get.back();
        _showErrorDialog(
          context,
          response['message'] ?? 'Payment verification failed',
        );
      }
    } catch (e) {
      _isProcessing = false;
      notifyListeners();
      Get.back();
      _showErrorDialog(context, 'Failed to process payment: $e');
    }
  }

  /// Handle payment error
  void _handlePaymentError(BuildContext context, String error) {
    _isProcessing = false;
    notifyListeners();

    // Get.back(); // Close PayPal screen
    print(error);

    // flutter_paypal_payment's message when PayPal rejects the OAuth token
    // (wrong keys or sandbox/live mismatch) — not meant for end users.
    final isCredentialError = error.contains('credentials seems incorrect');

    Get.dialog(
      MessageAlertDialog(
        title: 'Payment Failed'.tr,
        message: isCredentialError ? 'paypal_unavailable_message'.tr : error,
      ),
      barrierDismissible: false,
    );
  }

  /// Handle payment cancellation
  void _handlePaymentCancelled(BuildContext context) {
    _isProcessing = false;
    notifyListeners();

    // dialog
    Get.dialog(
      MessageAlertDialog(
        title: 'Payment Cancelled',
        message: 'You have cancelled the payment.',
      ),
      barrierDismissible: false,
    );
  }

  /// Refresh user data to update coins after successful payment
  Future<void> _refreshUserData(BuildContext context) async {
    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      await userViewModel.fetchUserData();
      await userViewModel.fetchBannersAndCoupons();
      print('User data refreshed successfully after payment');
    } catch (e) {
      print('Error refreshing user data: $e');
    }
  }

  /// Update coins immediately in UI (optimistic update)
  void _updateCoinsImmediately(BuildContext context, int coinsToAdd) {
    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      userViewModel.addCoins(coinsToAdd);
      print('Coins updated immediately in UI: +$coinsToAdd');
    } catch (e) {
      print('Error updating coins immediately: $e');
    }
  }

  static const String _pendingRechargeKey = 'pending_paypal_recharges';

  Future<List<Map<String, dynamic>>> _loadPendingRecharges() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingRechargeKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _savePendingRecharges(List<Map<String, dynamic>> list) async {
    final prefs = await SharedPreferences.getInstance();
    if (list.isEmpty) {
      await prefs.remove(_pendingRechargeKey);
    } else {
      await prefs.setString(_pendingRechargeKey, jsonEncode(list));
    }
  }

  Future<void> _removePendingRecharge(String transactionId) async {
    final list = await _loadPendingRecharges();
    list.removeWhere((e) => e['transaction_id'] == transactionId);
    await _savePendingRecharges(list);
  }

  /// Retries recharges that were paid on PayPal but not confirmed by the server
  /// (network/hosting error). Safe to call often; the server is idempotent.
  Future<void> retryPendingRecharges(BuildContext context) async {
    final list = await _loadPendingRecharges();
    if (list.isEmpty) return;
    var credited = false;
    for (final item in list) {
      final result = await _postRecharge(item);
      if (result['pending'] != true) {
        await _removePendingRecharge(item['transaction_id'].toString());
        if (result['success'] == true) credited = true;
      }
    }
    if (credited && context.mounted) {
      await _refreshUserData(context);
    }
  }

  /// Call API to recharge coins after successful payment.
  /// For PayPal the request is stored first and retried, so a paid order is
  /// never lost when the server answers with an error page.
  Future<Map<String, dynamic>> _rechargeCoins({
    required String transactionId,
    required String amount,
    required String currency,
    required String paymentMethod,
    required String status,
    required Map meta,
    required String coins,
    required String coupon_banner_id,
    String? coinSubtotal,
    String? advertiseBannerId,
  }) async {
    final payload = <String, dynamic>{
      'transaction_id': transactionId,
      'amount': amount,
      'currency': currency,
      'payment_method': paymentMethod,
      'status': status,
      'meta': jsonEncode(meta),
      'coin': coins,
      'coupon_banner_id': coupon_banner_id,
      if (coinSubtotal != null && coinSubtotal.isNotEmpty)
        'coin_subtotal': coinSubtotal,
      if (advertiseBannerId != null && advertiseBannerId.isNotEmpty)
        'advertise_banner_id': advertiseBannerId,
    };

    if (paymentMethod != 'paypal') return _postRecharge(payload);

    final list = await _loadPendingRecharges();
    list.removeWhere((e) => e['transaction_id'] == transactionId);
    list.add(payload);
    await _savePendingRecharges(list);

    Map<String, dynamic> result = {};
    for (var attempt = 0; attempt < 3; attempt++) {
      result = await _postRecharge(payload);
      if (result['pending'] != true) {
        await _removePendingRecharge(transactionId);
        return result;
      }
      await Future.delayed(Duration(seconds: 2 * (attempt + 1)));
    }
    return result; // still pending: stays stored for retryPendingRecharges
  }

  /// Single recharge attempt. Never throws; `pending: true` means the outcome
  /// is unknown (no JSON / network / server error) and the call may be retried.
  Future<Map<String, dynamic>> _postRecharge(
    Map<String, dynamic> payload,
  ) async {
    try {
      final url = '${ApiEndPoints.BASE_URL}coin-recharge';
      final token = await _apiClient.getToken();

      var request = http.MultipartRequest('POST', Uri.parse(url));

      request.headers.addAll({
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      });

      payload.forEach((k, v) => request.fields[k] = v.toString());

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 40),
      );
      final response = await http.Response.fromStream(streamedResponse);

      dynamic decoded;
      try {
        decoded = jsonDecode(response.body);
      } catch (_) {
        final preview =
            response.body.length > 200
                ? response.body.substring(0, 200)
                : response.body;
        debugPrint(
          'Coin Recharge non-JSON response: status=${response.statusCode} '
          'content-type=${response.headers['content-type']} body=$preview',
        );
        return {
          'success': false,
          'pending': true,
          'message': 'paypal_recharge_pending'.tr,
        };
      }

      debugPrint('Coin Recharge API Response: $decoded');
      if (decoded is! Map) {
        return {'success': false, 'pending': true, 'message': 'paypal_recharge_pending'.tr};
      }
      final data = Map<String, dynamic>.from(decoded);

      // Already recorded earlier (e.g. a retry after a lost response).
      if (response.statusCode == 422 &&
          response.body.contains('already been taken')) {
        return {'success': true, 'duplicate': true};
      }
      if (response.statusCode >= 500) {
        data['pending'] = true;
      }
      return data;
    } catch (e) {
      debugPrint('Error in coin recharge API: $e');
      return {
        'success': false,
        'pending': true,
        'message': 'Failed to connect to server: $e',
      };
    }
  }

  /// Show success dialog
  void _showSuccessDialog(
    BuildContext context,
    int coins,
    double totalAmount, {
    String currency = 'KRW',
  }) {
    final amountLabel =
        currency.toUpperCase() == 'USD'
            ? '\$${totalAmount.toStringAsFixed(2)}'
            : '${totalAmount.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')} ${"won".tr}';
    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Container(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Success Icon
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: Color(0xFFE6F7E6), // Light green background
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check,
                  color: Color(0xFF4CAF50), // Green checkmark
                  size: 30,
                ),
              ),

              SizedBox(height: 20),

              // Title
              Text(
                'Payment completed'.tr,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF333333),
                ),
                textAlign: TextAlign.center,
              ),

              SizedBox(height: 8),

              // Subtitle
              Text(
                'Coin charging has been completed.'.tr,
                style: TextStyle(fontSize: 14, color: Color(0xFF666666)),
                textAlign: TextAlign.center,
              ),

              SizedBox(height: 24),

              // Transaction Details Container
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Color(0xFFF8F8F8),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  children: [
                    // Recharge coin row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'recharge coin'.tr,
                          style: TextStyle(
                            fontSize: 14,
                            color: Color(0xFF333333),
                          ),
                        ),
                        Text(
                          '${coins.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]},')} ${"coins".tr}',
                          style: TextStyle(
                            fontSize: 14,
                            color: Color(0xFF333333),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),

                    SizedBox(height: 8),

                    // Payment amount row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'payment amount'.tr,
                          style: TextStyle(
                            fontSize: 14,
                            color: Color(0xFF333333),
                          ),
                        ),
                        Text(
                          amountLabel,
                          style: TextStyle(
                            fontSize: 14,
                            color: Color(0xFF333333),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              SizedBox(height: 24),

              // Check Button
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    Get.back(); // Close dialog
                    // Leave charging and open coin history after a successful purchase.
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      Get.off(() => CoinHistoryPage());
                    });
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    'check'.tr,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      barrierDismissible: false,
    );
  }

  /// Show error dialog
  void _showErrorDialog(BuildContext context, String message) {
    Get.dialog(
      AlertDialog(
        title: Row(
          children: [
            Icon(Icons.error, color: Colors.red, size: 30),
            SizedBox(width: 10),
            Text('Payment Failed'.tr),
          ],
        ),
        content: Text(message, textAlign: TextAlign.center),
        actions: [
          TextButton(
            onPressed: () {
              Get.back(); // Close dialog
            },
            child: Text('OK'.tr),
          ),
        ],
      ),
    );
  }

  /// Start a PayApp checkout. The server computes the price, talks to PayApp and
  /// credits the coins after PayApp's callback; the app only opens the pay page
  /// and waits for the confirmed status.
  Future<void> initiatePayAppPayment({
    required BuildContext context,
    required int coins,
    required String couponBannerId,
    String? advertiseBannerId,
  }) async {
    if (_isProcessing) return;
    try {
      _isProcessing = true;
      notifyListeners();

      // Prefer the logged-in profile phone so PayApp never asks again.
      final profilePhone = context.mounted
          ? Provider.of<UserViewModel>(context, listen: false)
              .userModel
              ?.data
              .phone
          : null;
      final trimmedPhone =
          (profilePhone != null &&
                  profilePhone.trim().isNotEmpty &&
                  profilePhone.trim().toLowerCase() != 'null')
              ? profilePhone.trim()
              : null;

      Map<String, dynamic> created = await _createPayAppPayment(
        coins: coins,
        couponBannerId: couponBannerId,
        advertiseBannerId: advertiseBannerId,
        phone: trimmedPhone,
      );

      // Only prompt when the profile truly has no usable phone number.
      if (created['success'] != true &&
          created['data'] is Map &&
          created['data']['code'] == 'phone_required') {
        final phone = await _promptForPhone();
        if (phone == null) {
          _isProcessing = false;
          notifyListeners();
          return;
        }
        created = await _createPayAppPayment(
          coins: coins,
          couponBannerId: couponBannerId,
          advertiseBannerId: advertiseBannerId,
          phone: phone,
        );
      }

      if (created['success'] != true || created['data'] == null) {
        _isProcessing = false;
        notifyListeners();
        _showErrorDialog(
          context,
          (created['message'] ?? 'Payment request failed').toString(),
        );
        return;
      }

      final data = created['data'] as Map<String, dynamic>;
      final int paymentId = int.parse(data['payment_id'].toString());
      final double paidAmount = double.tryParse(data['amount'].toString()) ?? 0;

      final result = await Get.to<PayAppCheckoutResult>(
        () => PayAppCheckoutScreen(
          payUrl: data['payurl'].toString(),
          fetchStatus: () => _fetchPayAppStatus(paymentId),
          onAbandon: () => _cancelPayAppPayment(paymentId),
        ),
      );

      _isProcessing = false;
      _lastTransactionId = data['order_id']?.toString();
      notifyListeners();

      if (!context.mounted) return;

      if (result == PayAppCheckoutResult.success) {
        await _refreshUserData(context);
        if (couponBannerId.isNotEmpty && context.mounted) {
          await context.read<UserViewModel>().fetchRegisteredCoupons();
        }
        _showSuccessDialog(context, coins, paidAmount);
      } else if (result == PayAppCheckoutResult.failed) {
        // Also clear the PayApp request if it is still open.
        await _cancelPayAppPayment(paymentId);
        _showErrorDialog(context, 'Payment was cancelled or failed.'.tr);
      } else if (result == PayAppCheckoutResult.pending) {
        // Rare: left while still unknown after a return URL. Refresh quietly;
        // coins may arrive once PayApp's callback lands.
        await _refreshUserData(context);
      } else {
        // onAbandon already cancelled the PayApp request; keep UX quiet.
        Get.snackbar(
          'Payment'.tr,
          'Payment cancelled'.tr,
          snackPosition: SnackPosition.TOP,
        );
      }
    } catch (e) {
      _isProcessing = false;
      notifyListeners();
      _showErrorDialog(context, 'Failed to process payment: $e');
    }
  }

  Future<Map<String, dynamic>> _createPayAppPayment({
    required int coins,
    required String couponBannerId,
    String? advertiseBannerId,
    String? phone,
  }) async {
    try {
      final token = await _apiClient.getToken();
      final response = await http.post(
        Uri.parse('${ApiEndPoints.BASE_URL}payapp/create'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
        body: {
          'coins': coins.toString(),
          if (couponBannerId.isNotEmpty) 'coupon_banner_id': couponBannerId,
          if (advertiseBannerId != null && advertiseBannerId.isNotEmpty)
            'advertise_banner_id': advertiseBannerId,
          if (phone != null) 'phone': phone,
        },
      );
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('PayApp create error: $e');
      return {'success': false, 'message': 'Failed to connect to server: $e'};
    }
  }

  /// Returns the payment status string (`pending`, `success`, `failed`, `refunded`).
  Future<String> _fetchPayAppStatus(int paymentId) async {
    final token = await _apiClient.getToken();
    final response = await http.get(
      Uri.parse('${ApiEndPoints.BASE_URL}payapp/status/$paymentId'),
      headers: {
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      },
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return (body['data']?['status'] ?? 'pending').toString();
  }

  /// Best-effort: cancel the PayApp merchant request so abandoned checkouts
  /// do not stack as open "Payment request" rows.
  Future<void> _cancelPayAppPayment(int paymentId) async {
    try {
      final token = await _apiClient.getToken();
      await http.post(
        Uri.parse('${ApiEndPoints.BASE_URL}payapp/cancel/$paymentId'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
    } catch (e) {
      debugPrint('PayApp cancel error: $e');
    }
  }

  Future<String?> _promptForPhone() async {
    final controller = TextEditingController();
    final result = await Get.dialog<String>(
      AlertDialog(
        title: Text('Phone number required'.tr),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(hintText: '01012345678'),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(), child: Text('Cancel'.tr)),
          TextButton(
            onPressed: () {
              final v = controller.text.trim();
              if (v.length >= 9) Get.back(result: v);
            },
            child: Text('OK'.tr),
          ),
        ],
      ),
      barrierDismissible: false,
    );
    return result;
  }

  /// Clear transaction data
  void clearTransaction() {
    _lastTransactionId = null;
    notifyListeners();
  }

  /// Initialize Stripe payment
  Future<void> initiateStripePayment({
    required BuildContext context,
    required double amount,
    double? coinRechargeOriginalAmount,
    String? coinSubtotalForRecharge,
    String? advertiseBannerIdForRecharge,
    required int coins,
    required String currency,
    required String coupon_banner_id,
  }) async {
    try {
      _isProcessing = true;
      notifyListeners();

      // Convert amount to smallest currency unit for Stripe
      // KRW is a zero-decimal currency (no cents), so we use the amount as-is
      // USD/EUR: multiply by 100 (e.g., $55.00 = 5500 cents)
      // KRW/JPY: use as-is (e.g., ₩55,000 = 55000)
      int amountInSmallestUnit;
      if (paypal_cfg.PaymentConfig.stripeCurrency.toLowerCase() == 'krw' ||
          paypal_cfg.PaymentConfig.stripeCurrency.toLowerCase() == 'jpy') {
        amountInSmallestUnit = amount.toInt(); // Zero-decimal currencies
      } else {
        amountInSmallestUnit = (amount * 100).toInt(); // Decimal currencies
      }

      // Create payment intent
      final paymentIntentData = await _createStripePaymentIntent(
        amount: amountInSmallestUnit,
        currency: paypal_cfg.PaymentConfig.stripeCurrency,
      );

      if (paymentIntentData == null ||
          paymentIntentData['client_secret'] == null) {
        throw Exception('Failed to create payment intent');
      }

      // Initialize payment sheet
      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: paymentIntentData['client_secret'],
          merchantDisplayName: AppName,
          style: ThemeMode.light,
          appearance: PaymentSheetAppearance(
            colors: PaymentSheetAppearanceColors(primary: Color(0xFF0066CC)),
          ),
        ),
      );

      // Present payment sheet
      await Stripe.instance.presentPaymentSheet();

      // Payment successful
      _isProcessing = false;
      notifyListeners();

      await _handlePaymentSuccess(
        context: context,
        paymentMethod: 'stripe',
        transactionId:
            paymentIntentData['id'] ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        amount: amount,
        coinRechargeOriginalAmount: coinRechargeOriginalAmount,
        coinSubtotalForRecharge: coinSubtotalForRecharge,
        advertiseBannerIdForRecharge: advertiseBannerIdForRecharge,
        coins: coins,
        currency: currency,
        paymentParams: paymentIntentData,
        coupon_banner_id: coupon_banner_id,
      );
    } on StripeException catch (e) {
      _isProcessing = false;
      notifyListeners();

      if (e.error.code == FailureCode.Canceled) {
        _handlePaymentCancelled(context);
      } else {
        _handlePaymentError(context, e.error.message ?? 'Payment failed');
      }
    } catch (e) {
      _isProcessing = false;
      notifyListeners();
      _handlePaymentError(context, 'Payment failed: $e');
    }
  }

  /// Create Stripe Payment Intent
  Future<Map<String, dynamic>?> _createStripePaymentIntent({
    required int amount,
    required String currency,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('https://api.stripe.com/v1/payment_intents'),
        headers: {
          'Authorization': 'Bearer ${paypal_cfg.PaymentConfig.stripeSecretKey}',
          'Content-Type': 'application/x-www-form-urlencoded',
        },
        body: {
          'amount': amount.toString(),
          'currency': currency,
          'payment_method_types[]': 'card',
        },
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        debugPrint('Failed to create payment intent: ${response.body}');
        return null;
      }
    } catch (e) {
      debugPrint('Error creating payment intent: $e');
      return null;
    }
  }

  /// Fetch coin history
  Future<Map<String, dynamic>> fetchCoinHistory() async {
    try {
      final url =
          '${ApiEndPoints.BASE_URL}coin-history?lang=${LocalizationService.getApiLanguageCode()}';
      final token = await _apiClient.getToken();

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        debugPrint('Coin History API Response: $responseData');
        return _normalizeCoinHistoryResponse(responseData);
      }

      // Older API returned 404 when the user has no transactions yet.
      if (response.statusCode == 404) {
        debugPrint('Coin history empty (404 treated as empty list)');
        return _emptyCoinHistoryResponse();
      }

      debugPrint('Failed to fetch coin history: ${response.body}');
      return {
        'success': false,
        'message': 'Failed to fetch coin history',
        'data': null,
      };
    } catch (e) {
      debugPrint('Error fetching coin history: $e');
      return {
        'success': false,
        'message': 'Failed to connect to server: $e',
        'data': null,
      };
    }
  }

  Map<String, dynamic> _emptyCoinHistoryResponse({int totalAvailable = 0}) {
    return {
      'success': true,
      'message': 'No history found',
      'data': {
        'total_available': totalAvailable,
        'total_used': 0,
        'total_charge': 0,
        'histories': <dynamic>[],
      },
    };
  }

  Map<String, dynamic> _normalizeCoinHistoryResponse(dynamic responseData) {
    if (responseData is! Map) {
      return {
        'success': false,
        'message': 'Failed to fetch coin history',
        'data': null,
      };
    }

    final map = Map<String, dynamic>.from(responseData);
    final message = (map['message'] ?? '').toString().toLowerCase();

    // Treat empty / Not Found payloads as a successful empty history.
    if (map['success'] != true) {
      if (message.contains('not found')) {
        return _emptyCoinHistoryResponse();
      }
      return {
        'success': false,
        'message': map['message'] ?? 'Failed to fetch coin history',
        'data': map['data'],
      };
    }

    final data = map['data'];
    if (data == null) {
      return _emptyCoinHistoryResponse();
    }

    if (data is Map) {
      final dataMap = Map<String, dynamic>.from(data);
      dataMap['histories'] ??= <dynamic>[];
      dataMap['total_available'] = _asCoinInt(dataMap['total_available']);
      dataMap['total_used'] = _asCoinInt(dataMap['total_used']);
      dataMap['total_charge'] = _asCoinInt(dataMap['total_charge']);
      map['data'] = dataMap;
    }

    return map;
  }

  int _asCoinInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }

  /// Fetch coin packages and store in provider
  Future<Map<String, dynamic>> fetchCoinPackages({
    bool forceRefresh = false,
  }) async {
    // Return cached data if already loaded and not forcing refresh
    if (_packagesLoaded && !forceRefresh) {
      return {
        'success': true,
        'message': 'Packages loaded from cache',
        'data': {
          'coin_packages': _coinPackages,
          'basic_package': _basicPackage,
          'custom_package': _customPackage,
        },
      };
    }

    try {
      _isLoadingPackages = true;
      notifyListeners();

      final url = '${ApiEndPoints.BASE_URL}coin-packages';
      final token = await _apiClient.getToken();

      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        debugPrint('Coin Packages API Response: $responseData');

        if (responseData['success'] == true && responseData['data'] != null) {
          _coinPackages = responseData['data']['coin_packages'];
          _basicPackage = responseData['data']['basic_package'];
          _customPackage = responseData['data']['custom_package'];
          _packagesLoaded = true;
          // Prefetch PayPal keys so English checkout is ready.
          ensurePayPalConfig();
        }

        _isLoadingPackages = false;
        notifyListeners();
        return responseData;
      } else {
        debugPrint('Failed to fetch coin packages: ${response.body}');
        _isLoadingPackages = false;
        notifyListeners();
        return {
          'success': false,
          'message': 'Failed to fetch coin packages',
          'data': null,
        };
      }
    } catch (e) {
      debugPrint('Error fetching coin packages: $e');
      _isLoadingPackages = false;
      notifyListeners();
      return {
        'success': false,
        'message': 'Failed to connect to server: $e',
        'data': null,
      };
    }
  }

  /// Clear coin packages cache
  void clearCoinPackagesCache() {
    _coinPackages = null;
    _basicPackage = null;
    _customPackage = null;
    _packagesLoaded = false;
    notifyListeners();
  }

  /// Initialize Kakao Pay payment
  /// Note: Requires iamport_flutter package to be properly installed
  /// Initialize Kakao Pay payment using PortOne V2 API
  void initiateKakaoPayPayment({
    required BuildContext context,
    required double amount,
    double? coinRechargeOriginalAmount,
    String? coinSubtotalForRecharge,
    String? advertiseBannerIdForRecharge,
    required int coins,
    required String currency,
    required String coupon_banner_id,
  }) {
    final String paymentId = 'payment-${DateTime.now().millisecondsSinceEpoch}';

    // Create payment request using PortOne V2 API
    final paymentRequest = PaymentRequest(
      storeId: payment_env.GlobalPaymentConfig.kakaoStoreId,
      paymentId: paymentId,
      orderName: '$coins Coins - ${payment_env.GlobalPaymentConfig.APP_NAME}',
      totalAmount: amount.toInt(),
      currency: PaymentCurrency.KRW,
      channelKey: payment_env.GlobalPaymentConfig.kakaoChannelKey,
      payMethod: PaymentPayMethod.easyPay, // For Kakao Pay
      appScheme: payment_env.GlobalPaymentConfig.APP_SCHEME,
      // Optional: Specify Kakao Pay specifically
      // pg: PGCompany.kakaoPay, // This will be handled by channelKey
      // Customer information (optional in V2)
      // customerId: userViewModel.userModel?.data.id.toString() ?? 'guest',
      // customerName: userViewModel.userModel?.data.name ?? 'User',
      // customerPhoneNumber: userViewModel.userModel?.data.phone ?? '010-0000-0000',
      // customerEmail: userViewModel.userModel?.data.email ?? 'user@example.com',
    );

    debugPrint("=" * 50);
    debugPrint("Initiating Kakao Pay Payment (V2)");
    debugPrint("Payment ID: $paymentId");
    debugPrint("Amount: ${amount.toInt()} KRW");
    debugPrint("Coins: $coins");
    debugPrint("Store ID: ${payment_env.GlobalPaymentConfig.kakaoStoreId}");
    debugPrint(
      "Channel Key: ${payment_env.GlobalPaymentConfig.kakaoChannelKey}",
    );
    debugPrint("=" * 50);

    // Navigate to Kakao Pay payment screen
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (BuildContext context) => Scaffold(
              appBar: AppBar(
                title: Text('Kakao Pay'.tr),
                backgroundColor: primaryColor,
                elevation: 0,
              ),
              body: PortonePayment(
                data: paymentRequest,
                initialChild: Center(
                  child: CircularProgressIndicator(color: primaryColor),
                ),
                callback: (PaymentResponse response) async {
                  debugPrint("=" * 50);
                  debugPrint("Kakao Pay Payment Success (V2)!");
                  debugPrint("Payment ID: ${response.paymentId}");
                  debugPrint("Full Response: ${response.toJson()}");
                  debugPrint("=" * 50);

                  try {
                    // Close payment screen
                    if (Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    }

                    // Handle successful payment
                    // In V2, paymentId is the transaction identifier
                    await _handlePaymentSuccess(
                      context: context,
                      paymentMethod: 'kakaopay',
                      transactionId: response.paymentId,
                      amount: amount,
                      coinRechargeOriginalAmount: coinRechargeOriginalAmount,
                      coinSubtotalForRecharge: coinSubtotalForRecharge,
                      advertiseBannerIdForRecharge: advertiseBannerIdForRecharge,
                      coins: coins,
                      currency: currency,
                      paymentParams: response.toJson(),
                      coupon_banner_id: coupon_banner_id,
                    );
                  } catch (e, stackTrace) {
                    debugPrint("Error processing Kakao Pay success: $e");
                    debugPrint("Stack trace: $stackTrace");
                    _handlePaymentError(
                      context,
                      'Payment processing error: $e',
                    );
                  }
                },
                onError: (Object? error) {
                  debugPrint("=" * 50);
                  debugPrint("Kakao Pay Payment Error (V2)");
                  debugPrint("Error: $error");
                  debugPrint("=" * 50);

                  // Close payment screen
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }

                  // Handle payment error
                  final errorMsg =
                      error?.toString() ?? 'Payment failed or was cancelled'.tr;
                  _handlePaymentError(context, errorMsg);
                },
              ),
            ),
      ),
    );
  }
}
