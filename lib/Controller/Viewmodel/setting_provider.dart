import 'dart:convert';
import 'package:deepinheart/Controller/Model/settings_model.dart';
import 'package:deepinheart/Controller/Model/emergency_announcement_model.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/Controller/locale_controller.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/main.dart';
import 'package:deepinheart/widgets/maintenance_dialog.dart';
import 'package:deepinheart/widgets/emergency_notice_dialog.dart';
import 'package:deepinheart/screens/mypage/policy_webview_screen.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:get/get.dart';
import 'package:provider/provider.dart';

class SettingProvider extends ChangeNotifier {
  SettingsModel? _settingsModel;
  bool _isLoading = false;
  String? _error;
  EmergencyAnnouncementModel? _emergencyAnnouncements;
  EmergencyAnnouncementModel? _announcements;
  bool _isLoadingAnnouncements = false;
  final Set<int> _trackedAnnouncementViewIds = {};

  // Getters
  SettingsModel? get settingsModel => _settingsModel;
  SettingsData? get settings => _settingsModel?.data;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasSettings => _settingsModel != null;
  EmergencyAnnouncementModel? get emergencyAnnouncements =>
      _emergencyAnnouncements;
  EmergencyAnnouncementModel? get announcements => _announcements;
  bool get isLoadingAnnouncements => _isLoadingAnnouncements;
  List<EmergencyAnnouncement> get activeEmergencyAnnouncements {
    if (_emergencyAnnouncements == null ||
        _emergencyAnnouncements!.data.isEmpty) {
      return [];
    }

    final now = DateTime.now();
    return _emergencyAnnouncements!.data.where((announcement) {
      try {
        final start = DateTime.parse(announcement.startDate);
        final end = DateTime.parse(announcement.endDate);
        return now.isAfter(start.subtract(Duration(seconds: 1))) &&
            now.isBefore(end.add(Duration(days: 1))) &&
            announcement.isActive &&
            announcement.status.toLowerCase() == 'active';
      } catch (e) {
        return false;
      }
    }).toList();
  }

  // Constructor - fetch settings immediately
  SettingProvider(BuildContext context) {
    // fetchSettings(context);
  }

  /// Fetch app settings from API
  Future<void> fetchSettings(BuildContext context) async {
    _isLoading = true;
    _error = null;
    //notifyListeners();

    try {
      debugPrint('📱 Fetching app settings...');

      final response = await http.get(
        Uri.parse('${ApiEndPoints.BASE_URL}settings'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['success'] == true) {
          _settingsModel = SettingsModel.fromJson(data);
          debugPrint('✅ Settings fetched successfully');
          debugPrint('   - Coin Price: ${settings?.bCoinPrice}');
          debugPrint('   - Number of Coins: ${settings?.bNumberOfCoins}');
          debugPrint('   - Price per Coin: ${settings?.coinPricePerUnit}');
          debugPrint('   - Service Shutdown: ${isServiceShutdown}');
          debugPrint('   - call type ${settings?.callServiceType}');
          
          if (navigatorKey.currentContext != null) {
            debugPrint('*Checking Maintenance Mode');
            await Future.delayed(Duration(seconds: 3));
            MaintenanceDialog.checkAndShow(context);

            // Check and show emergency announcements
            debugPrint('*Checking Emergency Announcements');
            await fetchEmergencyAnnouncements(context);
          }
        } else {
          _error = data['message'] ?? 'Failed to fetch settings';
          debugPrint('❌ Settings API error: $_error');
        }
        notifyListeners();
      } else {
        _error = 'Failed to fetch settings: ${response.statusCode}';
        debugPrint(
          '❌ Settings API failed: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      _error = 'Error fetching settings: $e';
      debugPrint('❌ Error fetching settings: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Refresh settings
  Future<void> refreshSettings(context) async {
    await fetchSettings(context);
  }

  /// Fetch emergency announcements from API
  Future<void> fetchEmergencyAnnouncements(BuildContext context) async {
    try {
      debugPrint('📢 Fetching emergency announcements...');

      final response = await http.get(
        Uri.parse(ApiEndPoints.EMERGENCY_ANNOUNCEMENTS),
        headers: {
          'Content-Type': 'application/json',

          // 'Authorization':
          //     'Bearer ${Provider.of<UserViewModel>(context, listen: false).userModel!.data.token}',
        },
      );
      print(":emergency announcements" + response.body);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['success'] == true) {
          _emergencyAnnouncements = EmergencyAnnouncementModel.fromJson(data);
          debugPrint('✅ Emergency announcements fetched successfully');
          debugPrint(
            '   - Total announcements: ${_emergencyAnnouncements!.data.length}',
          );

          // Check and show high priority emergency notices (on app launch)
          final activeAnnouncements = activeEmergencyAnnouncements;
          if (activeAnnouncements.isNotEmpty) {
            debugPrint(
              '   - Active announcements: ${activeAnnouncements.length}',
            );
            // Show high priority dialog after a short delay to avoid conflicts with maintenance dialog
            await Future.delayed(Duration(seconds: 1));
            if (navigatorKey.currentContext != null) {
              // Show high priority announcements immediately on app launch
              EmergencyNoticeDialog.checkAndShowHighPriority(
                context,
                activeAnnouncements,
              );
              // Also show low priority as notifications
              EmergencyNoticeDialog.checkAndShowLowPriority(
                context,
                activeAnnouncements,
              );
            }
          } else {
            debugPrint('   - No active announcements');
          }
        } else {
          debugPrint('❌ Emergency announcements API error: ${data['message']}');
        }
      } else {
        debugPrint(
          '❌ Emergency announcements API failed: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('❌ Error fetching emergency announcements: $e');
    }
  }

  /// Fetch all announcements from API (GET /api/announcements with Bearer token).
  /// Response: { "success": true, "message": "...", "data": [ { id, title, category, content, type, start_date, end_date, ... } ] }
  Future<void> fetchAnnouncements(BuildContext context) async {
    _isLoadingAnnouncements = true;
    notifyListeners();

    try {
      debugPrint('📢 Fetching announcements...');

      final headers = <String, String>{'Content-Type': 'application/json'};
      final token =
          Provider.of<UserViewModel>(
            context,
            listen: false,
          ).userModel?.data.token;
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final response = await http.get(
        Uri.parse(ApiEndPoints.ANNOUNCEMENTS),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['success'] == true) {
          _announcements = EmergencyAnnouncementModel.fromJson(data);
          debugPrint('✅ Announcements fetched successfully');
          debugPrint(
            '   - Total announcements: ${_announcements!.data.length}',
          );
        } else {
          debugPrint('❌ Announcements API error: ${data['message']}');
        }
      } else {
        debugPrint(
          '❌ Announcements API failed: ${response.statusCode} - ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('❌ Error fetching announcements: $e');
    } finally {
      _isLoadingAnnouncements = false;
      notifyListeners();
    }
  }

  Future<void> trackAnnouncementView(
    BuildContext context,
    int announcementId,
  ) async {
    if (announcementId <= 0 || _trackedAnnouncementViewIds.contains(announcementId)) {
      return;
    }

    try {
      final headers = <String, String>{
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      };
      final token =
          Provider.of<UserViewModel>(
            context,
            listen: false,
          ).userModel?.data.token;
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }

      final response = await http.post(
        Uri.parse(ApiEndPoints.announcementTrackView(announcementId)),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true && data['data'] != null) {
          _trackedAnnouncementViewIds.add(announcementId);
          final viewsRaw = data['data']['views'];
          final views =
              viewsRaw is int
                  ? viewsRaw
                  : int.tryParse(viewsRaw?.toString() ?? '');
          if (views != null) {
            _updateLocalAnnouncementViews(announcementId, views);
            notifyListeners();
          }
        }
      } else {
        debugPrint(
          'Announcement view track failed: ${response.statusCode} ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('Error tracking announcement view: $e');
    }
  }

  void _updateLocalAnnouncementViews(int announcementId, int views) {
    _announcements = _replaceAnnouncementViews(_announcements, announcementId, views);
    _emergencyAnnouncements = _replaceAnnouncementViews(
      _emergencyAnnouncements,
      announcementId,
      views,
    );
  }

  EmergencyAnnouncementModel? _replaceAnnouncementViews(
    EmergencyAnnouncementModel? model,
    int announcementId,
    int views,
  ) {
    if (model == null) return null;

    final updated = model.data.map((announcement) {
      if (announcement.id != announcementId) return announcement;
      return EmergencyAnnouncement(
        id: announcement.id,
        title: announcement.title,
        category: announcement.category,
        content: announcement.content,
        type: announcement.type,
        startDate: announcement.startDate,
        endDate: announcement.endDate,
        exposureTarget: announcement.exposureTarget,
        topFixed: announcement.topFixed,
        priority: announcement.priority,
        views: views,
        status: announcement.status,
        statusLabel: announcement.statusLabel,
        isActive: announcement.isActive,
        isScheduled: announcement.isScheduled,
        isEnded: announcement.isEnded,
        createdAt: announcement.createdAt,
      );
    }).toList();

    return EmergencyAnnouncementModel(
      success: model.success,
      message: model.message,
      data: updated,
    );
  }

  /// Calculate coin value in locale currency
  /// Formula: (b_coin_price[_usd] / b_number_of_coins) * coins
  double calculateCoinValue(int coins) {
    if (settings == null) return 0;
    return settings!.calculateCoinValue(
      coins,
      useUsd: LocalizationService.getApiLanguageCode() == 'en',
    );
  }

  /// Converts a KRW amount (e.g. counselor revenue from the API) to USD using
  /// the admin basic-package prices (`b_coin_price_usd` / `b_coin_price`).
  /// Returns null when either price is not configured.
  double? krwToUsd(num krw) {
    final s = settings;
    if (s == null || s.bCoinPrice <= 0 || s.bCoinPriceUsd <= 0) return null;
    return krw * s.bCoinPriceUsd / s.bCoinPrice;
  }

  /// Get formatted coin value string
  String getFormattedCoinValue(int coins, {String currencySymbol = '\$'}) {
    final value = calculateCoinValue(coins);
    final isUsd = LocalizationService.getApiLanguageCode() == 'en';
    final symbol = isUsd ? '\$' : currencySymbol;
    return '$symbol${value.toStringAsFixed(isUsd ? 2 : 0)}';
  }

  /// Get coin price per unit in the active locale currency
  double get coinPricePerUnit =>
      settings?.coinPricePerUnitForLocale(
        useUsd: LocalizationService.getApiLanguageCode() == 'en',
      ) ??
      0;

  int get withdrawalFeePercent => settings?.withdrawalFeePercent ?? 10;

  double get withdrawalFeeRate => settings?.withdrawalFeeRate ?? 0.10;

  int get minWithdrawalCoins => settings?.minWithdrawalCoins ?? 1000;

  /// Settlement guide bullets from admin (EN/KO), one line per bullet.
  List<String> settlementGuideLines() {
    final isKo = Get.locale?.languageCode == 'ko';
    final en = settings?.settlementGuideEn ?? '';
    final ko = settings?.settlementGuideKo ?? '';
    var raw = isKo ? (ko.isNotEmpty ? ko : en) : (en.isNotEmpty ? en : ko);
    if (raw.isEmpty) {
      return isKo
          ? _defaultSettlementGuideKo
          : _defaultSettlementGuideEn;
    }
    return raw
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
  }

  /// My Page company footer from admin (EN/KO). Empty if not configured.
  String companyFooterText() {
    final isKo = Get.locale?.languageCode == 'ko';
    final en = settings?.companyFooterEn ?? '';
    final ko = settings?.companyFooterKo ?? '';
    return isKo ? (ko.isNotEmpty ? ko : en) : (en.isNotEmpty ? en : ko);
  }

  static const List<String> _defaultSettlementGuideEn = [
    'Settlement processing occurs on the 10th of each month',
    'Funds are deposited within 3-5 business days after withdrawal request',
    'Minimum withdrawal amount is 1,000 coins',
    'A 10% fee is deducted upon withdrawal',
    'Withdrawal requests are processed manually',
  ];

  static const List<String> _defaultSettlementGuideKo = [
    '정산 처리는 매월 10일에 진행됩니다',
    '출금 요청 후 3-5 영업일 내에 입금됩니다',
    '최소 출금 금액은 1,000 코인입니다',
    '출금 시 10% 수수료가 차감됩니다',
    '출금 요청은 수동으로 처리됩니다',
  ];

  /// Check if app is in maintenance mode
  /// Admin toggle: Korean sign-ups must pass Bootpay identity verification.
  bool get ageVerificationEnabled => settings?.ageVerificationEnabled ?? false;

  String get bootpayAppId => settings?.bootpayAppId ?? '';

  String get bootpayAndroidAppId =>
      (settings?.bootpayAndroidAppId.isNotEmpty ?? false)
          ? settings!.bootpayAndroidAppId
          : bootpayAppId;

  String get bootpayIosAppId => settings?.bootpayIosAppId ?? '';

  String get bootpayJsAppId => settings?.bootpayJsAppId ?? '';

  bool get isInMaintenanceMode => settings?.showMaintenanceMode ?? false;

  /// Check if service is completely shut down
  bool get isServiceShutdown => settings?.completeServiceShutdown ?? false;

  /// Get minimum supported version
  String get minimumSupportedVersion => settings?.minimumSupportedVersion ?? '';

  /// Get customer service phone
  String get customerServicePhone => settings?.customerPhoneService ?? '';

  /// Get customer service email
  String get customerServiceEmail => settings?.customerServiceEmail ?? '';

  // Maintenance/Shutdown Settings Getters
  String get maintenanceMessage => settings?.maintenanceMessage ?? '';
  String get maintenanceStartTime => settings?.maintenanceStartTime ?? '';
  String get maintenanceEndTime => settings?.maintenanceEndTime ?? '';
  String get serviceShutdownMessage => settings?.serviceShutdownMessage ?? '';

  // Registration/Login Settings Getters
  bool get isEmailRegistrationEnabled => settings?.emailRegistration ?? true;
  bool get isPhoneRegistrationEnabled => settings?.phoneRegistration ?? true;
  bool get isKakaoIntegrationEnabled => settings?.kakaoIntegration ?? true;
  bool get isAppleIntegrationEnabled => settings?.appleIntegration ?? true;
  bool get isGoogleIntegrationEnabled => settings?.googleIntegration ?? false;
  bool get isFacebookIntegrationEnabled =>
      settings?.facebookIntegration ?? false;
  bool get isNaverIntegrationEnabled => settings?.naverIntegration ?? false;

  /// True when at least one social button would render on this platform
  /// (Apple is iOS-only). Drives the "Or Login with" / "Quick Sign Up" section.
  bool get hasAnySocialLogin =>
      isGoogleIntegrationEnabled ||
      isFacebookIntegrationEnabled ||
      isNaverIntegrationEnabled ||
      isKakaoIntegrationEnabled ||
      (defaultTargetPlatform == TargetPlatform.iOS &&
          isAppleIntegrationEnabled);

  // Nickname Validation Settings
  int get minNicknameLength => settings?.minNicknameLength ?? 0;
  int get maxNicknameLength => settings?.maxNicknameLength ?? 0;
  bool get allowSpecialCharactersInNickname =>
      settings?.allowSpecialCharactersInNickname ?? true;
  String get prohibitedWords => settings?.prohibitedWords ?? '';

  // Profile Settings Getters
  bool get isProfileNameEnabled => settings?.profileName ?? true;
  bool get isProfilePhotoEnabled => settings?.profilePhoto ?? true;
  bool get isProfileSelfIntroEnabled => settings?.profileSelfIntro ?? true;

  // Service Settings Getters
  bool get isSpecializationEnabled => settings?.specialization ?? true;
  bool get isExperienceEnabled => settings?.experience ?? true;
  bool get isCertificatesEnabled => settings?.certificates ?? true;

  // Document Requirements Getters
  bool get isIdCardCopyRequired => settings?.idCardCopy ?? false;
  bool get isLicenseCopyRequired => settings?.licenseCopy ?? false;
  bool get isResumeRequired => settings?.resume ?? false;
  bool get isApplicationSelfIntroRequired =>
      settings?.applicationSelfIntro ?? false;
  bool get isBankAccountCopyRequired => settings?.bankAccountCopy ?? false;

  /// Validate nickname according to settings
  String? validateNickname(String nickname) {
    if (nickname.isEmpty) {
      return "Please enter a nickname".tr;
    }

    // Check minimum length
    if (minNicknameLength > 0 && nickname.length < minNicknameLength) {
      return "Nickname must be at least $minNicknameLength characters".tr;
    }

    // Check maximum length
    if (maxNicknameLength > 0 && nickname.length > maxNicknameLength) {
      return "Nickname must not exceed $maxNicknameLength characters".tr;
    }

    // Check for prohibited words
    if (prohibitedWords.isNotEmpty) {
      List<String> prohibited =
          prohibitedWords
              .split(',')
              .map((w) => w.trim().toLowerCase())
              .toList();
      String lowerNickname = nickname.toLowerCase();
      for (String word in prohibited) {
        if (word.isNotEmpty && lowerNickname.contains(word)) {
          return "Nickname contains prohibited word".tr;
        }
      }
    }

    // Check special characters
    if (!allowSpecialCharactersInNickname) {
      final specialCharRegex = RegExp(r'[!@#$%^&*(),.?":{}|<>]');
      if (specialCharRegex.hasMatch(nickname)) {
        return "Nickname cannot contain special characters".tr;
      }
    }

    return null; // Valid
  }

  /// Appends ?lang=en|ko to policy URLs for server-hosted legal pages.
  String localizedPolicyUrl(String baseLink) {
    final link = baseLink.trim();
    if (link.isEmpty) {
      return '';
    }

    final lang = Get.locale?.languageCode == 'ko' ? 'ko' : 'en';
    final uri = Uri.parse(link);
    final params = Map<String, String>.from(uri.queryParameters);
    params['lang'] = lang;

    return uri.replace(queryParameters: params).toString();
  }

  String get termsOfUsePolicyUrl {
    final link = (settings?.termsOfUseLink ?? '').trim();
    if (link.isNotEmpty) return link;
    return '${ApiEndPoints.siteOrigin}/terms-and-conditions';
  }

  String get privacyPolicyUrl {
    final link = (settings?.privacyPolicyLink ?? '').trim();
    if (link.isNotEmpty) return link;
    return '${ApiEndPoints.siteOrigin}/privacy-policy';
  }

  String get marketingInfoPolicyUrl {
    final link = (settings?.marketingInfoLink ?? '').trim();
    if (link.isNotEmpty) return link;
    return '${ApiEndPoints.siteOrigin}/marketing-information';
  }

  void launchTermsPolicy() => openPolicyInApp(
        title: 'Terms of Service'.tr,
        baseLink: termsOfUsePolicyUrl,
      );

  void launchPrivacyPolicy() => openPolicyInApp(
        title: 'Privacy Policy'.tr,
        baseLink: privacyPolicyUrl,
      );

  void launchMarketingPolicy() => openPolicyInApp(
        title: 'Marketing Information'.tr,
        baseLink: marketingInfoPolicyUrl,
      );

  /// Opens policy pages inside the app (WebView), not the system browser.
  void openPolicyInApp({required String title, required String baseLink}) {
    final url = localizedPolicyUrl(baseLink);
    if (url.isEmpty) {
      return;
    }
    Get.to(() => PolicyWebViewScreen(title: title, url: url));
  }

  @Deprecated('Use openPolicyInApp — policies open in-app now.')
  void launchPolicyUrl(String baseLink) {
    openPolicyInApp(title: 'Policy'.tr, baseLink: baseLink);
  }

  /// HTML for consultation booking cancellation/refund policy (admin EN/KO).
  String consultationCancellationRefundPolicyHtml() {
    final isKo = Get.locale?.languageCode == 'ko';
    final en = settings?.consultationCancellationRefundPolicyEn ?? '';
    final ko = settings?.consultationCancellationRefundPolicyKo ?? '';
    var raw = isKo ? (ko.isNotEmpty ? ko : en) : (en.isNotEmpty ? en : ko);
    if (raw.isEmpty) {
      raw = isKo
          ? _defaultConsultationCancellationRefundPolicyKo
          : _defaultConsultationCancellationRefundPolicyEn;
    }
    if (!raw.contains('<')) {
      return '<p>$raw</p>';
    }
    return raw;
  }

  static const String _defaultConsultationCancellationRefundPolicyEn =
      'This service operates on a system where charged coins are automatically deducted in proportion to the real-time consultation time provided. Consequently, separate purchase cancellations are not possible. You can check the status of your used or held coins on the [Coin History] page, and you can apply for a refund for any unused amounts after charging.';

  static const String _defaultConsultationCancellationRefundPolicyKo =
      '본 서비스는 실시간으로 제공되는 상담 시간에 비례하여 충전된 코인이 자동으로 차감되는 방식이며, 이에 따라 별도의 구매 취소는 불가합니다. 사용 또는 보유된 코인의 현황은 [코인 내역] 페이지에서 확인하실 수 있으며, 충전 후 미사용 액에 대해서는 환불을 신청하실 수 있습니다.';
}
