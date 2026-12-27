import 'package:deepinheart/Controller/Model/coupon_banner_model.dart';
import 'package:deepinheart/screens/home/widget/sub_category_chip.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Whether an advertising banner allows repeat discount use per user.
bool allowsMultipleUses(Advertisement advertisement) {
  return advertisement.allowMultipleDiscountUsesPerUser;
}

/// True when any active advertisement linked to [couponBannerId] allows repeat use.
bool allowsMultipleUsesForCoupon(
  int couponBannerId,
  List<Advertisement> advertisements,
) {
  if (couponBannerId <= 0) return false;
  for (final ad in advertisements) {
    if (ad.linkedCouponBannerId == couponBannerId &&
        ad.allowMultipleDiscountUsesPerUser) {
      return true;
    }
  }
  return false;
}

/// Resolves multiple-use flag from registration + linked advertisements.
bool resolveMultipleUsesForRegisteredCoupon({
  required bool registrationAllowsMultiple,
  required int couponBannerId,
  required List<Advertisement> advertisements,
}) {
  if (registrationAllowsMultiple) return true;
  return allowsMultipleUsesForCoupon(couponBannerId, advertisements);
}

/// Localized "Multiple Uses" / "다회사용가" pill for banners and coupons.
class MultipleUsesBadge extends StatelessWidget {
  final bool compact;
  final bool forDarkBackground;
  final Color? accentColor;

  const MultipleUsesBadge({
    Key? key,
    this.compact = false,
    this.forDarkBackground = false,
    this.accentColor,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final label = 'Multiple Uses'.tr;
    final color = accentColor ?? (forDarkBackground ? orangeColor : primaryColor);

    if (forDarkBackground) {
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 4 : 6,
        ),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.85)),
        ),
        child: CustomText(
          text: label,
          fontSize: compact ? FontConstants.font_12 : FontConstants.font_14,
          weight: FontWeightConstants.medium,
          color: color,
        ),
      );
    }

    return SubCategoryChip(
      text: label,
      color: color,
      fontSize: compact ? FontConstants.font_12 : FontConstants.font_14,
    );
  }
}
