import 'dart:async';
import 'dart:convert';

import 'package:bootpay/bootpay.dart';
import 'package:bootpay/model/extra.dart';
import 'package:bootpay/model/payload.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Why identity verification did not succeed. Mapped to localized text in UI.
enum IdentityVerifyFailure {
  none,
  notConfigured,
  noInternet,
  cancelled,
  underage,
  duplicate,
  failed,
}

/// Verified identity returned by `POST /identity/verify`.
/// Only [token] is sent back on register; the server ignores client values.
class VerifiedIdentity {
  final String token;
  final String name;
  final String phone;
  final String birthDate; // yyyy-MM-dd
  final String gender; // male | female

  const VerifiedIdentity({
    required this.token,
    required this.name,
    required this.phone,
    required this.birthDate,
    required this.gender,
  });

  factory VerifiedIdentity.fromJson(Map<String, dynamic> j) => VerifiedIdentity(
        token: (j['verification_token'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        phone: (j['phone'] ?? '').toString(),
        birthDate: (j['birth_date'] ?? '').toString(),
        gender: (j['gender'] ?? '').toString(),
      );
}

/// Drives Bootpay (PG: KCP) identity verification, then asks the backend to
/// re-verify the receipt server-side (never trust the client result).
class IdentityVerificationProvider extends ChangeNotifier {
  bool _isLoading = false;
  VerifiedIdentity? _identity;
  IdentityVerifyFailure _failure = IdentityVerifyFailure.none;
  String? _serverMessage;

  bool get isLoading => _isLoading;
  VerifiedIdentity? get identity => _identity;
  bool get isVerified => _identity != null;
  IdentityVerifyFailure get failure => _failure;

  /// Message from the server (English from API), if any.
  String? get serverMessage => _serverMessage;

  void reset() {
    _identity = null;
    _failure = IdentityVerifyFailure.none;
    _serverMessage = null;
    _isLoading = false;
    notifyListeners();
  }

  /// Opens the Bootpay identity sheet and resolves with the verified identity,
  /// or null (see [failure]).
  Future<VerifiedIdentity?> verify({
    required BuildContext context,
    required String androidAppId,
    required String iosAppId,
    String jsAppId = '',
  }) async {
    if (_isLoading) return null;

    final android = androidAppId.trim();
    final ios = iosAppId.trim();
    final js = jsAppId.trim();
    // Current platform must have its own Application ID (Bootpay rejects mismatches).
    final platformId = defaultTargetPlatform == TargetPlatform.iOS
        ? ios
        : defaultTargetPlatform == TargetPlatform.android
            ? android
            : (js.isNotEmpty ? js : android);
    if (platformId.isEmpty) {
      return _fail(IdentityVerifyFailure.notConfigured);
    }

    _isLoading = true;
    _identity = null;
    _failure = IdentityVerifyFailure.none;
    _serverMessage = null;
    notifyListeners();

    final receiptId = await _requestReceiptId(
      context,
      android: android.isNotEmpty ? android : platformId,
      ios: ios.isNotEmpty ? ios : platformId,
      js: js.isNotEmpty ? js : platformId,
    );
    if (receiptId == null) {
      _isLoading = false;
      if (_failure == IdentityVerifyFailure.none) {
        _failure = IdentityVerifyFailure.cancelled;
      }
      notifyListeners();
      return null;
    }

    return _verifyOnServer(receiptId);
  }

  Future<String?> _requestReceiptId(
    BuildContext context, {
    required String android,
    required String ios,
    required String js,
  }) {
    final completer = Completer<String?>();
    Timer? closeFallback;

    void finish(String? v) {
      closeFallback?.cancel();
      if (!completer.isCompleted) completer.complete(v);
    }

    final payload = Payload()
      ..androidApplicationId = android
      ..iosApplicationId = ios
      ..webApplicationId = js
      ..pg = 'KCP'
      ..method = '본인인증'
      ..orderName = '본인인증'
      ..authenticationId = DateTime.now().millisecondsSinceEpoch.toString()
      ..items = null
      ..extra = (Extra()..openType = 'iframe');

    Bootpay().requestAuthentication(
      context: context,
      payload: payload,
      showCloseButton: false,
      onCancel: (String data) {
        debugPrint('Bootpay onCancel: $data');
        finish(null);
      },
      onError: (String data) {
        debugPrint('Bootpay onError: $data');
        _failure = IdentityVerifyFailure.failed;
        finish(null);
      },
      onClose: () {
        if (!kIsWeb) Bootpay().dismiss(context);
        // Bootpay often fires onClose before/around onDone after KCP success.
        // Defer cancel so onDone can still deliver receipt_id.
        closeFallback?.cancel();
        closeFallback = Timer(const Duration(milliseconds: 800), () {
          if (!completer.isCompleted) {
            debugPrint('Bootpay onClose fallback → cancelled');
            finish(null);
          }
        });
      },
      onIssued: (String data) {},
      onConfirm: (String data) => true,
      onDone: (String data) {
        debugPrint('Bootpay onDone: $data');
        final receiptId = _extractReceiptId(data);
        if (receiptId == null || receiptId.isEmpty) {
          debugPrint('Bootpay onDone missing receipt_id');
          _failure = IdentityVerifyFailure.failed;
          finish(null);
          return;
        }
        finish(receiptId);
      },
    );

    return completer.future;
  }

  String? _extractReceiptId(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = Map<String, dynamic>.from(decoded);

      String? from(Map<String, dynamic> m) {
        for (final key in ['receipt_id', 'receiptId', 'receiptID']) {
          final v = m[key];
          if (v != null && v.toString().trim().isNotEmpty) {
            return v.toString().trim();
          }
        }
        return null;
      }

      final direct = from(map);
      if (direct != null) return direct;

      final data = map['data'];
      if (data is Map) {
        final nested = from(Map<String, dynamic>.from(data));
        if (nested != null) return nested;
      }
    } catch (_) {}
    return null;
  }

  Future<VerifiedIdentity?> _verifyOnServer(String receiptId) async {
    try {
      final response = await http
          .post(
            Uri.parse(ApiEndPoints.IDENTITY_VERIFY),
            headers: const {
              'accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'receipt_id': receiptId}),
          )
          .timeout(const Duration(seconds: 45));

      Map<String, dynamic> body = {};
      try {
        final d = jsonDecode(response.body);
        if (d is Map<String, dynamic>) body = d;
      } catch (_) {}

      if (response.statusCode == 200 && body['success'] == true) {
        final data = body['data'];
        if (data is Map<String, dynamic>) {
          final id = VerifiedIdentity.fromJson(data);
          if (id.token.isNotEmpty) {
            _identity = id;
            _isLoading = false;
            notifyListeners();
            return id;
          }
        }
        return _fail(IdentityVerifyFailure.failed);
      }

      _serverMessage = body['message']?.toString();
      final code = _errorCode(body);
      if (response.statusCode == 409 || code == 'duplicate_identity') {
        return _fail(IdentityVerifyFailure.duplicate);
      }
      if (code == 'underage') return _fail(IdentityVerifyFailure.underage);
      return _fail(IdentityVerifyFailure.failed);
    } on TimeoutException {
      return _fail(IdentityVerifyFailure.noInternet);
    } catch (e) {
      debugPrint('identity verify error: $e');
      return _fail(IdentityVerifyFailure.noInternet);
    }
  }

  String? _errorCode(Map<String, dynamic> body) {
    final data = body['data'];
    if (data is Map && data['code'] != null) return data['code'].toString();
    if (body['code'] != null) return body['code'].toString();
    if (body['error_code'] != null) return body['error_code'].toString();
    return null;
  }

  VerifiedIdentity? _fail(IdentityVerifyFailure f) {
    _failure = f;
    _isLoading = false;
    notifyListeners();
    return null;
  }
}
