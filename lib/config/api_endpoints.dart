import 'dart:io';

class ApiEndPoints {
  // Production API URL (overridden at runtime from Firestore / cache).
  static bool isProduction = true;

  /// Compile-time fallback; runtime value is [productionmainUrl].
  /// Alibaba Simple Application Server (DeepInHeart).
  static const String defaultProductionMainUrl = 'http://8.213.156.13';

  static String _productionMainUrl = defaultProductionMainUrl;

  static String get productionmainUrl => _productionMainUrl;

  /// Normalizes origin URL: trims, drops trailing `/`, requires scheme+host.
  static String? normalizeMainUrl(String? raw) {
    if (raw == null) return null;
    var value = raw.trim();
    if (value.isEmpty) return null;
    while (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return null;
    }
    return '${uri.scheme}://${uri.host}${uri.hasPort ? ':${uri.port}' : ''}';
  }

  static void applyProductionMainUrl(String url) {
    final normalized = normalizeMainUrl(url);
    if (normalized == null) return;
    _productionMainUrl = normalized;
  }

  static String get productionBaseUrl => '$_productionMainUrl/api/';

  static String get baseUrl {
    // If production mode is enabled, use production URL
    if (isProduction) {
      return productionBaseUrl;
    }
//ipconfig getifaddr en0
//php artisan serve --host=0.0.0.0 --port=8000
    // Development mode — same /api/ path as production (typical Laravel local server)
    if (Platform.isAndroid) {
      // Android emulator uses 192.168.1.17 to reach the host machine's localhost
      // For a physical device, use your computer's LAN IP instead of 192.168.1.17
      return 'http://192.168.1.9:8000/api/';
    }
    return 'http://127.0.0.1:8000/api/';
  }

  /// Site origin for static files (uploads, storage) — no `/api` suffix.
  ///
  /// Always derived from [baseUrl] in dev so media URLs match the API host
  /// (e.g. physical device LAN IP). Mismatched IPs break banner/profile images.
  static String get siteOrigin {
    if (isProduction) {
      return productionmainUrl;
    }
    final uri = Uri.parse(baseUrl);
    final port = uri.hasPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$port';
  }

  static String _mergeApiBase(String base, String pathAfterPrefix) {
    final b = base.endsWith('/') ? base : '$base/';
    var p = pathAfterPrefix;
    while (p.startsWith('/')) {
      p = p.substring(1);
    }
    return '$b$p';
  }

  /// Rewrites media/API URLs for the active environment.
  ///
  /// Upload paths (`/uploads/...`, `/storage/...`) use [siteOrigin], not `/api/`.
  static String fixApiUrl(String? url) {
    if (url == null || url.isEmpty) return '';

    var fixedUrl = url.trim();
    if (fixedUrl.isEmpty) return '';

    final uri = Uri.tryParse(fixedUrl);
    if (uri != null && uri.hasScheme && uri.host.isNotEmpty) {
      var path = uri.path;
      if (path.startsWith('/api/uploads/') || path.startsWith('/api/storage/')) {
        path = path.replaceFirst('/api', '');
      }
      if (path.startsWith('/uploads/') ||
          path.startsWith('/storage/') ||
          path.startsWith('/public/')) {
        return '$siteOrigin$path';
      }
    }

    if (fixedUrl.startsWith('uploads/') ||
        fixedUrl.startsWith('/uploads/') ||
        fixedUrl.startsWith('storage/') ||
        fixedUrl.startsWith('/storage/')) {
      final path = fixedUrl.startsWith('/') ? fixedUrl : '/$fixedUrl';
      return '$siteOrigin$path';
    }

    final localhostPatterns = [
      'http://127.0.0.1:8000/api/',
      'http://127.0.0.1:8000/api',
      'http://localhost:8000/api/',
      'http://localhost:8000/api',
      'http://192.168.1.17:8000/api/',
      'http://192.168.1.17:8000/api',
      'http://192.168.1.9:8000/api/',
      'http://192.168.1.9:8000/api',
      'http://127.0.0.1:8000',
      'http://localhost:8000',
      'http://192.168.1.17:8000',
      'http://192.168.1.9:8000',
      'http://127.0.0.1',
      'http://localhost',
    ];

    // Current runtime origin first, then known historical hosts.
    final productionPatterns = [
      '$productionmainUrl/api/',
      '$productionmainUrl/api',
      productionmainUrl,
      'http://8.213.156.13/api/',
      'http://8.213.156.13/api',
      'http://8.213.156.13',
      'http://deepinheart.page.place/api/',
      'http://deepinheart.page.place/api',
      'http://deepinheart.page.place',
      'https://deepinheart.page.place/api/',
      'https://deepinheart.page.place/api',
      'https://deepinheart.page.place',
      'https://deepinheart.aijsonviewer.online/api/',
      'https://deepinheart.aijsonviewer.online/api',
      'http://deepinheart.savevidtool.com/api/',
      'http://deepinheart.savevidtool.com/api',
      'https://deepinheart.aijsonviewer.online',
      'http://deepinheart.savevidtool.com',
      'https://admin.tawasulequizworld.com',
      'http://admin.tawasulequizworld.com',
    ];

    final targetBase = isProduction ? productionBaseUrl : baseUrl;

    String rewriteWithBase(String base, String remainder) {
      final r = remainder.startsWith('/') ? remainder : '/$remainder';
      if (r.startsWith('/uploads/') ||
          r.startsWith('/storage/') ||
          r.startsWith('/public/')) {
        return '$siteOrigin$r';
      }
      if (r.startsWith('/api/uploads/') || r.startsWith('/api/storage/')) {
        return '$siteOrigin${r.replaceFirst('/api', '')}';
      }
      return _mergeApiBase(base, remainder);
    }

    if (isProduction) {
      for (final pattern in localhostPatterns) {
        if (fixedUrl.startsWith(pattern)) {
          fixedUrl = rewriteWithBase(
            targetBase,
            fixedUrl.substring(pattern.length),
          );
          break;
        }
      }
    } else {
      for (final pattern in localhostPatterns) {
        if (fixedUrl.startsWith(pattern)) {
          fixedUrl = rewriteWithBase(
            targetBase,
            fixedUrl.substring(pattern.length),
          );
          break;
        }
      }
      for (final pattern in productionPatterns) {
        if (fixedUrl.startsWith(pattern)) {
          fixedUrl = rewriteWithBase(
            targetBase,
            fixedUrl.substring(pattern.length),
          );
          break;
        }
      }
    }

    return fixedUrl;
  }

  static const SecretKey =
      'Basic MzA2OTo4YTA2M2M3ZS01M2U3LTQ3YmYtOWUxYS00OTY2ZmUyZjhhYWY=';

  /// Resolves to [productionBaseUrl] when [isProduction] is true, else local [baseUrl].
  static String get BASE_URL => baseUrl;

  static String get IDENTITY_VERIFY => BASE_URL + "identity/verify";
  static String get USERLOGIN => BASE_URL + "user/login";
  static String get WITHDRAW_ACCOUNT => BASE_URL + "withdraw-account";
  static String get SOCIALLOGIN => BASE_URL + "sociallogin";
  static String get COUNSELOR_DASHBOARD => BASE_URL + "counselor-dashboard";
  static String get COUNSELOR_APPOINTMENT => BASE_URL + "counselor-appointment";
  static String counselorAppointmentCancel(int appointmentId) =>
      '${BASE_URL}counselor-appointment-cancel?appointment_id=$appointmentId';
  static String get COUNSELOR_APPROVAL => BASE_URL + "counselor-approval";
  static String get COUNSELOR_REVENUE =>
      BASE_URL + "counselor-revenue-statements";
  static String get CONSULT_NOW => BASE_URL + "consult-now";
  static String get COIN_UPDATE => BASE_URL + "coin-update";
  static String get UPDATE_TIME => BASE_URL + "update-time";
  static String get GENERATE_AGORA_TOKEN => BASE_URL + "generate-token";
  static String get AGORA_WEBHOOK => BASE_URL + "agora-webhook";
  static String get FAQ_AND_REVIEWS => BASE_URL + "faq-and-reviews";
  static String get COUNSELOR_REVIEWS => BASE_URL + "review-feedbacks";
  static String get REVIEW_REPLY => BASE_URL + "review-reply";
  static String get FAVORITE_CLIENTS => BASE_URL + "favorite-clients";
  static String counselorClientDetails(int userId) =>
      '${BASE_URL}counselor/client/$userId';
  static String get COUNSELOR_BLOCK_CLIENT => BASE_URL + "counselor/block-client";
  static String get COUNSELOR_UNBLOCK_CLIENT =>
      BASE_URL + "counselor/unblock-client";
  static String get CONVERSATIONS => BASE_URL + "conversations";
  static String get CONVERSATIONS_FIND_OR_CREATE =>
      BASE_URL + "conversations/find-or-create";
  static String conversationMessages(int conversationId) =>
      '${BASE_URL}conversations/$conversationId/messages';
  static String sendInboxMessage(int conversationId) =>
      '${BASE_URL}conversations/$conversationId/messages';
  static String markInboxAsRead(int conversationId) =>
      '${BASE_URL}conversations/$conversationId/mark-as-read';
  static String get CHECK_EMAIL_EXISTS => BASE_URL + "check-exit-email";
  static String get NOTIFICATIONS => BASE_URL + "notifications";
  static String get NOTIFICATION_READ => BASE_URL + "notifications/read";
  static String get NOTIFICATION_READ_ALL =>
      BASE_URL + "notifications/read-all";
  static String notificationDelete(String id) => '${BASE_URL}notifications/$id';
  static String get NOTIFICATION_DELETE_ALL => '${BASE_URL}notifications';
  static String get FORGOT_PASSWORD => BASE_URL + "forget-password";
  static String get FIND_ID => BASE_URL + "find-id";
  static String get RECENT_APPOINTMENTS => BASE_URL + "recent-appointments";
  static String get MESSAGES_MARK_AS_READ => BASE_URL + "messages/mark-as-read";
  static String get NOTIFICATION_SETTINGS =>
      BASE_URL + "notifications/settings";
  static String get NOTIFICATION_SETTING => BASE_URL + "notifications/setting";
  static String get UPDATE_IS_AVAILABLE => BASE_URL + "update-is-available";
  static String get UPDATE_FCM_TOKEN => BASE_URL + "update-fcm-token";
  static String get EMERGENCY_ANNOUNCEMENTS =>
      BASE_URL + "announcements/emergency";
  static String get ANNOUNCEMENTS => BASE_URL + "announcements";
  static String announcementTrackView(int id) =>
      '${BASE_URL}announcements/$id/view';
  static String get INQUIRIES => BASE_URL + "inquiries";
  static String get PACKAGE_ADD => BASE_URL + "package/add";
  static String get SEARCH => BASE_URL + "search";
  static String get POPULAR_HASHTAGS => BASE_URL + "popular-hashtags";
  static String get BANNERS => BASE_URL + "banners";
  static String bannerTrackView(int id) => '${BASE_URL}banners/$id/view';
  static String bannerTrackClick(int id) => '${BASE_URL}banners/$id/click';
  static String get REGISTER_COUPON => BASE_URL + "register-coupon";
  static String get REGISTERED_COUPONS => BASE_URL + "registered-coupons";
  static String registeredCouponDelete(int id) =>
      '${BASE_URL}registered-coupons/$id';
}
