import 'package:deepinheart/Controller/Model/coupon_banner_model.dart';

class RegisteredCouponModel {
  final bool success;
  final String message;
  final RegisteredCouponData data;

  RegisteredCouponModel({
    required this.success,
    required this.message,
    required this.data,
  });

  factory RegisteredCouponModel.fromJson(Map<String, dynamic> json) {
    return RegisteredCouponModel(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      data: RegisteredCouponData.fromJson(json['data'] ?? {}),
    );
  }
}

class RegisteredCouponData {
  final List<RegisteredCoupon> registeredCoupons;
  final List<RegisteredCoupon> usedAndExpiredCoupons;

  RegisteredCouponData({
    required this.registeredCoupons,
    required this.usedAndExpiredCoupons,
  });

  factory RegisteredCouponData.fromJson(Map<String, dynamic> json) {
    return RegisteredCouponData(
      registeredCoupons: (json['registered_coupons'] as List<dynamic>?)
              ?.map((x) => RegisteredCoupon.fromJson(x))
              .toList() ??
          [],
      usedAndExpiredCoupons:
          (json['used_and_expired_coupons'] as List<dynamic>?)
                  ?.map((x) => RegisteredCoupon.fromJson(x))
                  .toList() ??
              [],
    );
  }
}

class RegisteredCoupon {
  final int id;
  final CouponBanner couponBanner;
  final Advertisement? advertiseBanner;
  final String? couponName;
  final int isUsed; // 1 = used, 0 = not used
  final String registeredAt;
  final bool allowMultipleDiscountUsesPerUser;
  final String? effectiveStartDate;
  final String? effectiveEndDate;

  RegisteredCoupon({
    required this.id,
    required this.couponBanner,
    this.advertiseBanner,
    this.couponName,
    required this.isUsed,
    required this.registeredAt,
    this.allowMultipleDiscountUsesPerUser = false,
    this.effectiveStartDate,
    this.effectiveEndDate,
  });

  factory RegisteredCoupon.fromJson(Map<String, dynamic> json) {
    final dynamic rawUsed = json['is_used'];
    final int isUsed =
        (rawUsed == true ||
                rawUsed == 1 ||
                rawUsed == '1' ||
                rawUsed == 'true')
            ? 1
            : 0;

    final embedded = CouponBanner.fromJson(
      json['coupon_banner'] as Map<String, dynamic>? ?? {},
    );
    final advertiseBannerJson =
        json['advertise_banner'] as Map<String, dynamic>?;
    final rootCouponName = json['coupon_name']?.toString().trim();

    return RegisteredCoupon(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id'] ?? 0}') ?? 0,
      couponBanner: embedded,
      advertiseBanner: advertiseBannerJson != null &&
              advertiseBannerJson.isNotEmpty
          ? Advertisement.fromJson(advertiseBannerJson)
          : null,
      couponName:
          rootCouponName != null && rootCouponName.isNotEmpty
              ? rootCouponName
              : null,
      isUsed: isUsed,
      registeredAt: json['registered_at']?.toString() ?? '',
      allowMultipleDiscountUsesPerUser:
          json['allow_multiple_discount_uses_per_user'] == true ||
              json['allow_multiple_discount_uses_per_user'] == 1 ||
              json['allow_multiple_discount_uses_per_user'] == '1',
      effectiveStartDate: json['effective_start_date']?.toString(),
      effectiveEndDate: json['effective_end_date']?.toString(),
    );
  }

  String get _resolvedEndDate {
    final effective = effectiveEndDate?.trim() ?? '';
    if (effective.isNotEmpty) return effective;

    final adEnd = advertiseBanner?.endDate.trim() ?? '';
    if (adEnd.isNotEmpty) return adEnd;

    return couponBanner.endDate;
  }

  /// Display name from Coupon & Banner (`banner_name`), not Basic Settings.
  String resolvedCouponName(CouponBanner canonical) {
    final adName = advertiseBanner?.bannerName.trim() ?? '';
    if (adName.isNotEmpty) {
      return adName;
    }
    final apiName = couponName?.trim() ?? '';
    if (apiName.isNotEmpty) {
      return apiName;
    }
    return canonical.couponName.trim();
  }

  /// Description from linked advertise banner when available.
  String resolvedDescription(CouponBanner canonical) {
    final adDescription = advertiseBanner?.description?.trim() ?? '';
    if (adDescription.isNotEmpty) {
      return adDescription;
    }
    return canonical.description.trim();
  }

  // Check if coupon is used
  bool get used => isUsed == 1;

  // Check if coupon is expired based on effective end (advertise banner when linked)
  bool get isExpired => CouponExpirationFormatter.isExpiredAt(_resolvedEndDate);

  // Helper method to format expiration date
  String get formattedExpirationDate =>
      CouponExpirationFormatter.formatExpirationLabel(_resolvedEndDate);
}

