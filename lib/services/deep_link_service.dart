import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:deepinheart/config/payment_config.dart';
import 'package:deepinheart/screens/auth/login_View.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

/// Handles deep links that return users to the app (e.g. after password reset).
class DeepLinkService {
  DeepLinkService._();

  static final DeepLinkService instance = DeepLinkService._();

  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSubscription;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final initialUri = await _appLinks.getInitialLink();
      if (initialUri != null) {
        _handleUri(initialUri);
      }
    } catch (e) {
      debugPrint('Deep link initial URI error: $e');
    }

    _linkSubscription = _appLinks.uriLinkStream.listen(
      _handleUri,
      onError: (Object error) {
        debugPrint('Deep link stream error: $error');
      },
    );
  }

  void dispose() {
    _linkSubscription?.cancel();
    _linkSubscription = null;
    _initialized = false;
  }

  void _handleUri(Uri uri) {
    if (!_isLoginDeepLink(uri)) return;

    Future.microtask(() {
      Get.offAll(() => SignInScreen());
    });
  }

  bool _isLoginDeepLink(Uri uri) {
    if (uri.scheme != GlobalPaymentConfig.APP_SCHEME) return false;
    if (uri.host.isEmpty || uri.host == 'login') return true;
    if (uri.path == '/login' || uri.path.endsWith('/login')) return true;
    return false;
  }
}
