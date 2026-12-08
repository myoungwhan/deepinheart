import 'package:deepinheart/config/api_endpoints.dart';

class SettingsModel {
  final bool success;
  final String message;
  final SettingsData data;

  SettingsModel({
    required this.success,
    required this.message,
    required this.data,
  });

  factory SettingsModel.fromJson(Map<String, dynamic> json) {
    return SettingsModel(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      data: SettingsData.fromJson(json['data'] ?? {}),
    );
  }
}

class SettingsData {
  // Customer Service
  final String customerPhoneService;
  final String customerServiceEmail;

  // App Version
  final String appVersion;
  final String minimumSupportedVersion;

  // Maintenance Mode
  final bool showMaintenanceMode;
  final String maintenanceMessage;
  final String maintenanceStartTime;
  final String maintenanceEndTime;
  final bool completeServiceShutdown;
  final String serviceShutdownMessage;

  // Registration Options
  final bool emailRegistration;
  final bool phoneRegistration;
  final bool kakaoIntegration;
  final bool appleIntegration;
  final bool googleIntegration;
  final bool facebookIntegration;
  final bool naverIntegration;

  // Nickname Settings
  final int minNicknameLength;
  final int maxNicknameLength;
  final bool allowSpecialCharactersInNickname;
  final String prohibitedWords;

  // Document Requirements
  final bool idCardCopy;
  final bool licenseCopy;
  final bool resume;
  final bool applicationSelfIntro;
  final bool bankAccountCopy;

  // Profile Settings
  final bool profileName;
  final bool profilePhoto;
  final bool profileSelfIntro;
  final bool specialization;
  final bool experience;
  final bool certificates;

  // Bonus Coins Settings
  final int bNumberOfCoins;
  final int bCoinPrice;
  /// Admin USD price for the basic coin package (English app / PayPal).
  final double bCoinPriceUsd;

  /// Bootpay (KCP) identity verification for Korean registrations.
  final bool ageVerificationEnabled;
  /// Legacy single ID (usually Android). Prefer platform-specific fields.
  final String bootpayAppId;
  final String bootpayAndroidAppId;
  final String bootpayIosAppId;
  final String bootpayJsAppId;

  // Counselor withdrawal / settlement
  final int withdrawalFeePercent;
  final int minWithdrawalCoins;
  final String settlementGuideEn;
  final String settlementGuideKo;

  /// My Page company footer under Logout (admin-editable).
  final String companyFooterEn;
  final String companyFooterKo;

  // Review Settings
  final bool hideNegativeReviews;
  final bool allowCounselorReviewResponses;
  final int reviewEditPeriod;

  // Coin Rate Settings
  final int minCoinRate;
  final int maxCoinRate;

  // Custom Amount Settings
  final int cusAmountOver;
  final int cusNumberOfCoins;
  final int cusPrice;
  final int cusDiscountRate;

  // Refund Policy
  final String refundPolicySection;
  final String consultationCancellationRefundPolicyEn;
  final String consultationCancellationRefundPolicyKo;

  // Review Settings (Additional)
  final String reviewFilterWords;
  final bool autoApproveReviews;

  // Push Notification Settings
  final bool allowGlobalPush;
  final bool pushSystemErrorAlerts;
  final bool pushPaymentNotifications;
  final bool pushBookingNotifications;
  final bool pushEventsPromotions;
  final String lowCoinBalanceThreshold;
  final String inactiveUserReminderDays;
  final bool pushBirthdayMessage;
  final String pushTemplateLowCoin;
  final String pushTemplateInactiveUser;
  final String pushTemplateBirthday;
  final String pushTemplateBookingConfirm;
  final String pushTemplateBookingCancel;

  // Call Service Settings
  final String callServiceType;
  final String agoraAppId;
  final String agoraAppCertificate;
  final String mediaServerUrl;
  final String mediaServerApiKey;

  // Policy Links
  final String privacyPolicyLink;
  final String termsOfUseLink;
  final String marketingInfoLink;

  // Tarot URLs
  final String tarotCounselorsUrl;
  final String tarotQuerentsUrl;

  // Backup Settings
  final bool logHistoryEnabled;
  final bool autoBackupEnabled;
  final String backupFrequency;
  final int backupRetentionDays;
  final double vat;

  /// Admin-controlled payment method switches (`payapp`, `stripe`, `paypal`, `kakaopay`).
  final Map<String, bool> paymentMethods;

  bool isPaymentMethodEnabled(String method) => paymentMethods[method] ?? false;

  SettingsData({
    this.paymentMethods = const {'payapp': true},
    required this.customerPhoneService,
    required this.customerServiceEmail,
    required this.appVersion,
    required this.minimumSupportedVersion,
    required this.showMaintenanceMode,
    required this.maintenanceMessage,
    required this.maintenanceStartTime,
    required this.maintenanceEndTime,
    required this.completeServiceShutdown,
    required this.serviceShutdownMessage,
    required this.emailRegistration,
    required this.phoneRegistration,
    required this.kakaoIntegration,
    required this.appleIntegration,
    this.googleIntegration = false,
    this.facebookIntegration = false,
    this.naverIntegration = false,
    required this.minNicknameLength,
    required this.maxNicknameLength,
    required this.allowSpecialCharactersInNickname,
    required this.prohibitedWords,
    required this.idCardCopy,
    required this.licenseCopy,
    required this.resume,
    required this.applicationSelfIntro,
    required this.bankAccountCopy,
    required this.profileName,
    required this.profilePhoto,
    required this.profileSelfIntro,
    required this.specialization,
    required this.experience,
    required this.certificates,
    required this.bNumberOfCoins,
    required this.bCoinPrice,
    this.bCoinPriceUsd = 0,
    this.ageVerificationEnabled = false,
    this.bootpayAppId = '',
    this.bootpayAndroidAppId = '',
    this.bootpayIosAppId = '',
    this.bootpayJsAppId = '',
    required this.withdrawalFeePercent,
    required this.minWithdrawalCoins,
    required this.settlementGuideEn,
    required this.settlementGuideKo,
    required this.companyFooterEn,
    required this.companyFooterKo,
    required this.hideNegativeReviews,
    required this.allowCounselorReviewResponses,
    required this.reviewEditPeriod,
    required this.minCoinRate,
    required this.maxCoinRate,
    required this.cusAmountOver,
    required this.cusNumberOfCoins,
    required this.cusPrice,
    required this.cusDiscountRate,
    required this.refundPolicySection,
    required this.consultationCancellationRefundPolicyEn,
    required this.consultationCancellationRefundPolicyKo,
    required this.reviewFilterWords,
    required this.autoApproveReviews,
    required this.allowGlobalPush,
    required this.pushSystemErrorAlerts,
    required this.pushPaymentNotifications,
    required this.pushBookingNotifications,
    required this.pushEventsPromotions,
    required this.lowCoinBalanceThreshold,
    required this.inactiveUserReminderDays,
    required this.pushBirthdayMessage,
    required this.pushTemplateLowCoin,
    required this.pushTemplateInactiveUser,
    required this.pushTemplateBirthday,
    required this.pushTemplateBookingConfirm,
    required this.pushTemplateBookingCancel,
    required this.callServiceType,
    required this.agoraAppId,
    required this.agoraAppCertificate,
    required this.mediaServerUrl,
    required this.mediaServerApiKey,
    required this.privacyPolicyLink,
    required this.termsOfUseLink,
    required this.marketingInfoLink,
    required this.tarotCounselorsUrl,
    required this.tarotQuerentsUrl,
    required this.logHistoryEnabled,
    required this.autoBackupEnabled,
    required this.backupFrequency,
    required this.backupRetentionDays,
    required this.vat,
  });

  factory SettingsData.fromJson(Map<String, dynamic> json) {
    return SettingsData(
      customerPhoneService: json['customer_phone_service'] ?? '',
      customerServiceEmail: json['customer_service_email'] ?? '',
      appVersion: json['app_version'] ?? '',
      minimumSupportedVersion: json['minimum_supported_version'] ?? '',
      showMaintenanceMode: _parseBool(json['show_maintenance_mode']),
      maintenanceMessage: json['maintenance_message'] ?? '',
      maintenanceStartTime: json['maintenance_start_time'] ?? '',
      maintenanceEndTime: json['maintenance_end_time'] ?? '',
      completeServiceShutdown: _parseBool(json['complete_service_shutdown']),
      serviceShutdownMessage: json['service_shutdown_message'] ?? '',
      emailRegistration: _parseBool(json['email_registration']),
      phoneRegistration: _parseBool(json['phone_registration']),
      kakaoIntegration: _parseBool(json['kakao_integration']),
      appleIntegration: _parseBool(json['apple_integration']),
      googleIntegration: _parseBool(json['google_integration']),
      facebookIntegration: _parseBool(json['facebook_integration']),
      naverIntegration: _parseBool(json['naver_integration']),
      minNicknameLength: _parseInt(json['min_nickname_length']),
      maxNicknameLength: _parseInt(json['max_nickname_length']),
      allowSpecialCharactersInNickname: _parseBool(
        json['allow_special_characters_in_nickname'],
      ),
      prohibitedWords: json['prohibited_words'] ?? '',
      idCardCopy: _parseBool(json['id_card_copy']),
      licenseCopy: _parseBool(
        json['lisence_copy'],
      ), // Note: API has typo "lisence"
      resume: _parseBool(json['resume']),
      applicationSelfIntro: _parseBool(json['application_self_intro']),
      bankAccountCopy: _parseBool(json['bank_account_copy']),
      profileName: _parseBool(json['profile_name']),
      profilePhoto: _parseBool(json['profile_photo']),
      profileSelfIntro: _parseBool(json['profile_self_intro']),
      specialization: _parseBool(json['specialization']),
      experience: _parseBool(json['experience']),
      certificates: _parseBool(json['certificates']),
      bNumberOfCoins: _parseInt(json['b_number_of_coins']),
      bCoinPrice: _parseInt(json['b_coin_price']),
      bCoinPriceUsd: _parseDouble(json['b_coin_price_usd']),
      ageVerificationEnabled: _parseBool(json['age_verification_enabled']),
      bootpayAppId: (json['bootpay_app_id'] ?? '').toString(),
      bootpayAndroidAppId: (json['bootpay_android_app_id'] ??
              json['bootpay_app_id'] ??
              '')
          .toString(),
      bootpayIosAppId: (json['bootpay_ios_app_id'] ?? '').toString(),
      bootpayJsAppId: (json['bootpay_js_app_id'] ?? '').toString(),
      withdrawalFeePercent: _parseInt(json['withdrawal_fee_percent'], fallback: 10),
      minWithdrawalCoins: _parseInt(json['min_withdrawal_coins'], fallback: 1000),
      settlementGuideEn: json['settlement_guide_en']?.toString() ?? '',
      settlementGuideKo: json['settlement_guide_ko']?.toString() ?? '',
      companyFooterEn: json['company_footer_en']?.toString() ?? '',
      companyFooterKo: json['company_footer_ko']?.toString() ?? '',
      hideNegativeReviews: _parseBool(
        json['hide_negitive_reviews'],
      ), // Note: API has typo "negitive"
      allowCounselorReviewResponses: _parseBool(
        json['allow_counselor_review_responses'],
      ),
      reviewEditPeriod: _parseInt(json['review_edit_period']),
      minCoinRate: _parseInt(json['min_coin_rate']),
      maxCoinRate: _parseInt(json['max_coin_rate']),
      cusAmountOver: _parseInt(json['cus_amount_over']),
      cusNumberOfCoins: _parseInt(json['cus_number_of_coins']),
      cusPrice: _parseInt(json['cus_price']),
      cusDiscountRate: _parseInt(json['cus_discount_rate']),
      refundPolicySection: json['refund_policy_section'] ?? '',
      consultationCancellationRefundPolicyEn:
          json['consultation_cancellation_refund_policy_en']?.toString() ?? '',
      consultationCancellationRefundPolicyKo:
          json['consultation_cancellation_refund_policy_ko']?.toString() ?? '',
      reviewFilterWords: json['review_filter_words']?.toString() ?? '',
      autoApproveReviews: _parseBool(json['auto_approve_reviews']),
      allowGlobalPush: _parseBool(json['allow_global_push']),
      pushSystemErrorAlerts: _parseBool(json['push_system_error_alerts']),
      pushPaymentNotifications: _parseBool(json['push_payment_notifications']),
      pushBookingNotifications: _parseBool(json['push_booking_notifications']),
      pushEventsPromotions: _parseBool(json['push_events_promotions']),
      lowCoinBalanceThreshold:
          json['low_coin_balance_threshold']?.toString() ?? '',
      inactiveUserReminderDays:
          json['inactive_user_reminder_days']?.toString() ?? '',
      pushBirthdayMessage: _parseBool(json['push_birthday_message']),
      pushTemplateLowCoin: json['push_template_low_coin']?.toString() ?? '',
      pushTemplateInactiveUser:
          json['push_template_inactive_user']?.toString() ?? '',
      pushTemplateBirthday: json['push_template_birthday']?.toString() ?? '',
      pushTemplateBookingConfirm:
          json['push_template_booking_confirm']?.toString() ?? '',
      pushTemplateBookingCancel:
          json['push_template_booking_cancel']?.toString() ?? '',
      callServiceType: json['call_service_type']?.toString() ?? '',
      agoraAppId: json['agora_app_id']?.toString() ?? '',
      agoraAppCertificate: json['agora_app_certificate']?.toString() ?? '',
      mediaServerUrl: _normalizeMediaServerUrl(
        json['webrtc_server_url']?.toString() ??
            json['media_server_url']?.toString() ??
            '',
      ),
      mediaServerApiKey:
          json['webrtc_server_api_key']?.toString() ??
          json['media_server_api_key']?.toString() ??
          '',
      privacyPolicyLink: json['privacy_policy_link']?.toString() ?? '',
      termsOfUseLink: json['terms_of_use_link']?.toString() ?? '',
      marketingInfoLink: json['marketing_info_link']?.toString() ?? '',
      tarotCounselorsUrl: json['tarot_counselors_url']?.toString() ?? '',
      tarotQuerentsUrl: json['tarot_querents_url']?.toString() ?? '',
      logHistoryEnabled: _parseBool(json['log_history_enabled']),
      autoBackupEnabled: _parseBool(json['auto_backup_enabled']),
      backupFrequency: json['backup_frequency']?.toString() ?? '',
      backupRetentionDays: _parseInt(json['backup_retention_days']),
      vat: double.parse(json['vat']?.toString() ?? '0'),
      paymentMethods: _parsePaymentMethods(json['payment_methods']),
    );
  }

  static Map<String, bool> _parsePaymentMethods(dynamic value) {
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), _parseBool(v)));
    }
    return const {'payapp': true};
  }

  /// Keep TURN URIs as-is; rewrite http(s) API hosts to the active origin.
  static String _normalizeMediaServerUrl(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return '';
    if (value.toLowerCase().startsWith('turn:')) return value;
    final fixed = ApiEndPoints.fixApiUrl(value);
    return ApiEndPoints.normalizeMainUrl(fixed) ?? fixed;
  }

  /// Parse string "1"/"0" or bool to bool
  static bool _parseBool(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is String) return value == '1' || value.toLowerCase() == 'true';
    if (value is int) return value == 1;
    return false;
  }

  /// Parse string or int to int
  static int _parseInt(dynamic value, {int fallback = 0}) {
    if (value == null || value == '') return fallback;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? fallback;
    if (value is double) return value.toInt();
    return fallback;
  }

  /// Counselor withdrawal fee as decimal (e.g. 10% => 0.10)
  double get withdrawalFeeRate => withdrawalFeePercent / 100.0;

  /// Calculate coin price per single coin (KRW). Prefer [coinPricePerUnitForLocale].
  double get coinPricePerUnit {
    if (bNumberOfCoins == 0) return 0;
    return bCoinPrice / bNumberOfCoins;
  }

  /// Per-coin rate in the currency matching [useUsd].
  double coinPricePerUnitForLocale({required bool useUsd}) {
    if (bNumberOfCoins == 0) return 0;
    final price = useUsd ? bCoinPriceUsd : bCoinPrice.toDouble();
    return price / bNumberOfCoins;
  }

  /// Calculate value in currency for given coins
  double calculateCoinValue(int coins, {bool useUsd = false}) {
    return coinPricePerUnitForLocale(useUsd: useUsd) * coins;
  }

  static double _parseDouble(dynamic value, {double fallback = 0}) {
    if (value == null || value == '') return fallback;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? fallback;
    return fallback;
  }
}
