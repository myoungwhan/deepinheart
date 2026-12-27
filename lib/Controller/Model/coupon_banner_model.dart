import 'package:deepinheart/Controller/Model/counselor_model.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/services/kst_date_time_service.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Shared expiration label + expiry checks for coupon banners and registrations.
/// All API datetimes are interpreted as KST wall-clock (matches Laravel Asia/Seoul).
class CouponExpirationFormatter {
  /// API date-only values often arrive as `YYYY-MM-DD 00:00:00`.
  static bool isMidnightOnly(DateTime kst) {
    return kst.hour == 0 &&
        kst.minute == 0 &&
        kst.second == 0 &&
        kst.millisecond == 0;
  }

  static bool hasTimeComponent(String raw, DateTime kst) {
    if (!raw.contains(':')) return false;
    return !isMidnightOnly(kst);
  }

  static String formatExpirationLabel(String endDate) {
    final trimmed = endDate.trim();
    if (trimmed.isEmpty) return '';

    final kst = KstDateTimeService.tryParseApiDateTime(trimmed);
    if (kst == null) return trimmed;

    final datePart =
        '${kst.year}.${kst.month.toString().padLeft(2, '0')}.${kst.day.toString().padLeft(2, '0')}';
    final hasTime = hasTimeComponent(trimmed, kst);

    if (hasTime) {
      final timePart =
          '${kst.hour.toString().padLeft(2, '0')}:${kst.minute.toString().padLeft(2, '0')}';
      final prefix = 'Up to'.tr.trim();
      final suffix = 'until_suffix'.tr.trim();
      if (prefix.isEmpty) {
        return '$datePart $timePart$suffix';
      }
      return '$prefix $datePart $timePart';
    }

    final prefix = 'Up to'.tr.trim();
    final suffix = 'until_suffix'.tr.trim();
    if (prefix.isEmpty) {
      return '$datePart$suffix';
    }
    return '$prefix $datePart';
  }

  static bool isExpiredAt(String endDate) {
    final trimmed = endDate.trim();
    if (trimmed.isEmpty) return false;

    final kst = KstDateTimeService.tryParseApiDateTime(trimmed);
    if (kst == null) return false;

    if (hasTimeComponent(trimmed, kst)) {
      return KstDateTimeService.nowUtc().isAfter(
        KstDateTimeService.kstToUtcInstant(kst),
      );
    }

    final endDay = DateTime(kst.year, kst.month, kst.day);
    final nowKst = KstDateTimeService.nowKst();
    final today = DateTime(nowKst.year, nowKst.month, nowKst.day);
    return today.isAfter(endDay);
  }
}

class CouponBannerModel {
  final bool success;
  final String message;
  final CouponBannerData data;

  CouponBannerModel({
    required this.success,
    required this.message,
    required this.data,
  });

  factory CouponBannerModel.fromJson(Map<String, dynamic> json) {
    return CouponBannerModel(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      data: CouponBannerData.fromJson(json['data'] ?? {}),
    );
  }
}

class CouponBannerData {
  final List<Advertisement> advertisements;
  final List<CouponBanner> couponBanners;

  CouponBannerData({
    required this.advertisements,
    required this.couponBanners,
  });

  factory CouponBannerData.fromJson(Map<String, dynamic> json) {
    return CouponBannerData(
      advertisements: (json['advertisements'] as List<dynamic>?)
              ?.map((x) => Advertisement.fromJson(x))
              .toList() ??
          [],
      couponBanners: (json['coupon_banners'] as List<dynamic>?)
              ?.map((x) => CouponBanner.fromJson(x))
              .toList() ??
          [],
    );
  }
}

class Advertisement {
  final int id;
  final String bannerImage;
  final String startDate;
  final String endDate;
  final String? externalLink;
  final String? description;
  final String exposureLocation;
  final String bannerType;

  /// App home placement: `top` (above Popular Advisors) or `bottom` (below).
  final String displayPosition;

  /// Headline from admin (`banner_name`).
  final String bannerName;

  /// CTA label (e.g. "Charge Now").
  final String? buttonText;

  /// Hex background for popup/slide CTA button (e.g. `#246596`).
  final String? buttonColor;

  /// `open_url` | `save_coupon` | `open_counselor`
  /// (legacy: `open_coin_charge`, `register_coupon`)
  final String ctaAction;

  /// When false, the CTA button is hidden on the banner in the app.
  final bool showCtaButton;

  final int? linkedCouponBannerId;

  /// Target counselor for the `open_counselor` CTA.
  final int? linkedCounselorId;

  /// Full counselor payload when the API embeds it; otherwise resolve by [linkedCounselorId].
  final CounselorData? linkedCounselor;

  /// When set, app can register without resolving from [CouponBanner] list.
  final String? linkedCouponCode;

  final String? promoHighlight;
  final String? footerText;

  /// When false, server records one discounted recharge per user per banner.
  final bool allowMultipleDiscountUsesPerUser;

  final bool status;

  bool get isPopup => bannerType.toLowerCase().trim() == 'popup';

  bool get isSlide => bannerType.toLowerCase().trim() == 'slide';

  bool get isTopPosition => displayPosition == 'top';

  bool get opensCounselorProfile =>
      ctaAction == 'open_counselor' && linkedCounselorId != null;

  static const Color _defaultCtaBackground = Color(0xFF246596);

  static Color ctaBackgroundColor(Advertisement advertisement) {
    return _parseHexColor(advertisement.buttonColor) ?? _defaultCtaBackground;
  }

  static Color ctaTextColor(Advertisement advertisement) {
    final background = ctaBackgroundColor(advertisement);
    return background.computeLuminance() > 0.65 ? Colors.black87 : Colors.white;
  }

  static Color? _parseHexColor(String? raw) {
    final value = raw?.trim();
    if (value == null || value.isEmpty) return null;

    var hex = value.startsWith('#') ? value.substring(1) : value;
    if (hex.length == 6) {
      hex = 'FF$hex';
    }
    if (hex.length != 8) return null;

    final parsed = int.tryParse(hex, radix: 16);
    if (parsed == null) return null;
    return Color(parsed);
  }

  Advertisement({
    required this.id,
    required this.bannerImage,
    required this.startDate,
    required this.endDate,
    this.externalLink,
    this.description,
    required this.exposureLocation,
    required this.bannerType,
    this.displayPosition = 'bottom',
    this.bannerName = '',
    this.buttonText,
    this.buttonColor,
    this.ctaAction = 'open_url',
    this.showCtaButton = true,
    this.linkedCouponBannerId,
    this.linkedCounselorId,
    this.linkedCounselor,
    this.linkedCouponCode,
    this.promoHighlight,
    this.footerText,
    this.allowMultipleDiscountUsesPerUser = true,
    this.status = true,
  });

  factory Advertisement.fromJson(Map<String, dynamic> json) {
    final rawLink = json['linked_coupon_code'];
    final linkedCode =
        rawLink == null ? null : rawLink.toString().trim();
    final rawCounselor = json['linked_counselor'];
    CounselorData? linkedCounselor;
    if (rawCounselor is Map) {
      try {
        linkedCounselor = CounselorData.fromJson(
          Map<String, dynamic>.from(rawCounselor),
        );
      } catch (_) {
        linkedCounselor = null;
      }
    }
    final linkedCounselorId = _asInt(json['linked_counselor_id']);
    return Advertisement(
      id: _asInt(json['id']),
      bannerImage: _fixBannerImage(json['banner_image']),
      startDate: json['start_date']?.toString() ?? '',
      endDate: json['end_date']?.toString() ?? '',
      externalLink: json['external_link']?.toString(),
      description: json['description']?.toString(),
      exposureLocation:
          (json['exposure_location'] ?? 'all').toString().toLowerCase(),
      bannerType: json['banner_type']?.toString() ?? '',
      displayPosition:
          json['display_position']?.toString().toLowerCase().trim() == 'top'
              ? 'top'
              : 'bottom',
      bannerName: json['banner_name']?.toString() ?? '',
      buttonText: json['button_text']?.toString(),
      buttonColor: json['button_color']?.toString(),
      ctaAction: (json['cta_action'] ?? 'open_url').toString().toLowerCase(),
      showCtaButton: json['show_cta_button'] == null
          ? true
          : json['show_cta_button'] == true ||
              json['show_cta_button'] == 1 ||
              json['show_cta_button'] == '1',
      linkedCouponBannerId: json['linked_coupon_banner_id'] == null
          ? null
          : _asInt(json['linked_coupon_banner_id']),
      linkedCounselorId: linkedCounselorId > 0 ? linkedCounselorId : null,
      linkedCounselor: linkedCounselor,
      linkedCouponCode:
          linkedCode != null && linkedCode.isNotEmpty ? linkedCode : null,
      promoHighlight: json['promo_highlight']?.toString(),
      footerText: json['footer_text']?.toString(),
      allowMultipleDiscountUsesPerUser: json['allow_multiple_discount_uses_per_user'] == null
          ? true
          : json['allow_multiple_discount_uses_per_user'] == true ||
              json['allow_multiple_discount_uses_per_user'] == 1 ||
              json['allow_multiple_discount_uses_per_user'] == '1',
      status: json['status'] == null
          ? true
          : json['status'] == true ||
              json['status'] == 1 ||
              json['status'] == '1',
    );
  }

  static int _asInt(dynamic value, [int fallback = 0]) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? fallback;
  }

  static String _fixBannerImage(dynamic v) {
    try {
      // ignore: avoid_dynamic_calls
      return ApiEndPoints.fixApiUrl(v?.toString() ?? '');
    } catch (_) {
      return v?.toString() ?? '';
    }
  }

  /// Resolves linked coupon from the banners payload when possible.
  CouponBanner? resolveLinkedCoupon(Iterable<CouponBanner> couponBanners) {
    final id = linkedCouponBannerId;
    if (id != null) {
      for (final c in couponBanners) {
        if (c.id == id) return c;
      }
    }
    final code = linkedCouponCode;
    if (code != null && code.trim().isNotEmpty) {
      final codeInt = int.tryParse(code.trim());
      for (final c in couponBanners) {
        if ('${c.couponCode}' == code.trim()) return c;
        if (codeInt != null && c.couponCode == codeInt) return c;
      }
    }
    return null;
  }
}

class CouponBanner {
  final int id;
  final String couponName;
  final String description;
  final int couponCode;
  final String bannerImage;
  final String startDate;
  final String endDate;
  final String discountAmount;
  /// Fixed-amount USD discount; null/empty when not configured.
  final String? discountAmountUsd;
  final int quantityIssued;
  final String couponType;
  final String couponScope;

  CouponBanner({
    required this.id,
    required this.couponName,
    required this.description,
    required this.couponCode,
    required this.bannerImage,
    required this.startDate,
    required this.endDate,
    required this.discountAmount,
    this.discountAmountUsd,
    required this.quantityIssued,
    required this.couponType,
    required this.couponScope,
  });

  factory CouponBanner.fromJson(Map<String, dynamic> json) {
    return CouponBanner(
      id: Advertisement._asInt(json['id']),
      couponName: json['coupon_name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      couponCode: Advertisement._asInt(json['coupon_code']),
      bannerImage: ApiEndPoints.fixApiUrl(json['banner_image']?.toString() ?? ''),
      startDate: json['start_date']?.toString() ?? '',
      endDate: json['end_date']?.toString() ?? '',
      // API may send number (5000) or string ("5000.00").
      discountAmount: json['discount_amount']?.toString() ?? '0.00',
      discountAmountUsd: json['discount_amount_usd']?.toString(),
      quantityIssued: Advertisement._asInt(json['quantity_issued']),
      couponType: json['coupon_type']?.toString() ?? '',
      couponScope: json['coupon_scope']?.toString() ?? '',
    );
  }

  // Helper method to check if coupon is expired
  bool get isExpired => CouponExpirationFormatter.isExpiredAt(endDate);

  /// Headline discount label for My Coupons card (separate from [couponName]).
  String get displayDiscountLabel {
    final type = couponType.toLowerCase();
    if (type == 'percentage') {
      final normalized = discountAmount.replaceAll(',', '.').trim();
      final amount = double.tryParse(normalized) ?? 0;
      if (amount <= 0) return '';
      final whole = amount == amount.roundToDouble();
      final value = whole ? amount.toInt().toString() : normalized;
      return '$value%';
    }
    if (type == 'fixed') {
      final parts = <String>[];
      final krw = double.tryParse(discountAmount.replaceAll(',', '.').trim()) ?? 0;
      if (krw > 0) {
        final whole = krw == krw.roundToDouble();
        final value =
            whole
                ? krw.toInt().toString().replaceAllMapped(
                  RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
                  (m) => '${m[1]},',
                )
                : discountAmount;
        parts.add('₩$value');
      }
      final usd =
          double.tryParse(
            (discountAmountUsd ?? '').replaceAll(',', '.').trim(),
          ) ??
          0;
      if (usd > 0) {
        parts.add('\$${usd.toStringAsFixed(usd == usd.roundToDouble() ? 0 : 2)}');
      }
      return parts.join(' / ');
    }
    return '';
  }

  // Helper method to format expiration date
  String get formattedExpirationDate =>
      CouponExpirationFormatter.formatExpirationLabel(endDate);

  /// [coinSubtotalKrw] — coin line before VAT (used for **percentage** discounts).
  /// [invoiceTotalKrw] — coin + VAT (cap for **fixed** discounts).
  ///
  /// When [useUsd] is true, fixed discounts use [discountAmountUsd].
  double discountKrwForCoinCharge({
    required double coinSubtotalKrw,
    required double invoiceTotalKrw,
    bool useUsd = false,
  }) {
    final type = couponType.toLowerCase();
    if (type == 'percentage') {
      final normalized = discountAmount.replaceAll(',', '.').trim();
      final d = double.tryParse(normalized) ?? 0;
      if (d <= 0 || coinSubtotalKrw <= 0) return 0;
      return (coinSubtotalKrw * d) / 100.0;
    }
    if (type == 'fixed') {
      final raw =
          useUsd
              ? (discountAmountUsd ?? '').replaceAll(',', '.').trim()
              : discountAmount.replaceAll(',', '.').trim();
      final d = double.tryParse(raw) ?? 0;
      if (d <= 0 || invoiceTotalKrw <= 0) return 0;
      return d.clamp(0, invoiceTotalKrw);
    }
    return 0;
  }
}

