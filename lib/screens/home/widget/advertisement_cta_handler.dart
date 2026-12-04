import 'package:deepinheart/Controller/Model/counselor_model.dart';
import 'package:deepinheart/Controller/Model/coupon_banner_model.dart';
import 'package:deepinheart/Controller/Viewmodel/service_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/screens/counselor/counselor_detail_screen.dart';
import 'package:deepinheart/screens/mypage/coins/coin_charging_screen.dart';
import 'package:deepinheart/services/coupon_register_api_message.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shared CTA routing for [Advertisement] strip and popup banners.
class AdvertisementCtaHandler {
  AdvertisementCtaHandler._();

  static bool _isSaveCouponAction(String action) {
    return action == 'save_coupon' || action == 'register_coupon';
  }

  static bool _isCoinChargeAction(String action) {
    return action == 'open_coin_charge';
  }

  static bool _hasLinkableCoupon(
    Advertisement advertisement,
    CouponBanner? linked,
  ) {
    if (linked != null) return true;
    final id = advertisement.linkedCouponBannerId;
    if (id != null && id > 0) return true;
    final code = advertisement.linkedCouponCode?.trim() ?? '';
    return code.isNotEmpty;
  }

  static void _showPromotionMessage(
    BuildContext context, {
    required String message,
    required bool isError,
  }) {
    UIHelper.showMySnak(context: context, message: message, isError: isError);
  }

  static ({int? bannerId, String code}) _resolveRegistrationPayload(
    Advertisement advertisement,
    UserViewModel vm,
    CouponBanner? linked,
  ) {
    final bannerId = advertisement.linkedCouponBannerId ?? linked?.id;

    var code =
        advertisement.linkedCouponCode ??
        (linked != null ? '${linked.couponCode}' : '');

    if (code.trim().isEmpty && bannerId != null && bannerId > 0) {
      for (final b in vm.couponBanners) {
        if (b.id == bannerId) {
          code = '${b.couponCode}';
          break;
        }
      }
    }

    return (bannerId: bannerId, code: code.trim());
  }

  static CouponBanner? _resolveLinkedCouponForCharge(
    Advertisement advertisement,
    UserViewModel vm,
    CouponBanner? linked,
  ) {
    if (linked != null) return linked;

    final bannerId = advertisement.linkedCouponBannerId;
    if (bannerId != null && bannerId > 0) {
      for (final b in vm.couponBanners) {
        if (b.id == bannerId) return b;
      }
    }

    return null;
  }

  static void _trackClick(UserViewModel vm, Advertisement advertisement) {
    vm.trackBannerClick(advertisement.id);
  }

  /// `open_counselor` CTA: opens [CounselorDetailScreen] for the linked counselor.
  /// Prefers the counselor embedded in the banners payload (fresh), then the
  /// in-memory counselor lists.
  static Future<void> _openLinkedCounselorProfile(
    BuildContext context,
    Advertisement advertisement,
    UserViewModel vm, {
    VoidCallback? onBeforeNavigate,
  }) async {
    final counselorId = advertisement.linkedCounselorId;
    CounselorData? counselor = advertisement.linkedCounselor;
    if (counselor == null && counselorId != null) {
      counselor = await context.read<ServiceProvider>().resolveCounselorById(
        counselorId,
      );
    }

    if (counselor == null) {
      if (!context.mounted) return;
      _showPromotionMessage(
        context,
        message: 'This counselor is not available right now.'.tr,
        isError: true,
      );
      return;
    }

    final sectionId =
        counselor.specialties.isNotEmpty
            ? counselor.specialties.first.id
            : (vm.texnomyData?.fortune.id ?? 1);

    onBeforeNavigate?.call();
    await Future<void>.delayed(Duration.zero);
    await Get.to(
      () => CounselorDetailScreen(model: counselor!, sectionId: sectionId),
    );
  }

  /// Ensures the linked coupon exists in the user's wallet (My Coupons).
  static Future<bool> _ensureLinkedCouponInWallet(
    BuildContext context,
    Advertisement advertisement,
    UserViewModel vm,
    CouponBanner? linked, {
    bool showSuccessMessage = true,
  }) async {
    final payload = _resolveRegistrationPayload(advertisement, vm, linked);
    final bannerId = payload.bannerId;
    final code = payload.code;

    if (code.isEmpty && (bannerId == null || bannerId <= 0)) {
      _showPromotionMessage(
        context,
        message: 'No coupon code for this promotion.'.tr,
        isError: true,
      );
      return false;
    }

    await vm.fetchRegisteredCoupons();

    if (bannerId != null &&
        bannerId > 0 &&
        vm.userHasAvailableRegistrationForCouponBanner(bannerId)) {
      if (showSuccessMessage) {
        _showPromotionMessage(
          context,
          message: 'Coupon saved to My Coupons'.tr,
          isError: false,
        );
      }
      return true;
    }

    final result = await vm.registerCoupon(
      code,
      couponBannerId: bannerId,
      advertiseBannerId: advertisement.id,
      openMyCouponsOnSuccess: false,
    );

    final msg = messageFromCouponRegisterApiResult(result);
    final localized =
        msg.isNotEmpty ? localizeCouponRegisterMessage(msg) : '';

    if (isCouponRegisterSuccess(result)) {
      final isNewSave = result['success'] == true || result['success'] == 1;
      final alreadySaved = result['alreadyRegistered'] == true;
      if (showSuccessMessage && (isNewSave || alreadySaved)) {
        _showPromotionMessage(
          context,
          message:
              isNewSave
                  ? 'Coupon saved to My Coupons'.tr
                  : (localized.isNotEmpty
                      ? localized
                      : 'You have already registered this coupon.'.tr),
          isError: false,
        );
      }
      await vm.fetchRegisteredCoupons();
      return true;
    }

    _showPromotionMessage(
      context,
      message:
          localized.isNotEmpty
              ? localized
              : 'Failed to register coupon'.tr,
      isError: true,
    );
    await vm.fetchBannersAndCoupons();
    return false;
  }

  /// Body tap: save linked coupon to My Coupons (or open the linked counselor).
  static Future<void> handlePromoBodyTap(
    BuildContext context,
    Advertisement advertisement,
    UserViewModel vm, {
    VoidCallback? onBeforeNavigate,
  }) async {
    _trackClick(vm, advertisement);
    if (advertisement.opensCounselorProfile) {
      await _openLinkedCounselorProfile(
        context,
        advertisement,
        vm,
        onBeforeNavigate: onBeforeNavigate,
      );
      return;
    }
    final linked = advertisement.resolveLinkedCoupon(vm.couponBanners);

    if (!_hasLinkableCoupon(advertisement, linked)) {
      _showPromotionMessage(
        context,
        message: 'No coupon code for this promotion.'.tr,
        isError: true,
      );
      return;
    }

    final saved = await _ensureLinkedCouponInWallet(
      context,
      advertisement,
      vm,
      linked,
      showSuccessMessage: true,
    );
    if (!saved) return;

    onBeforeNavigate?.call();
    await Future<void>.delayed(Duration.zero);
  }

  /// Button tap: save coupon to wallet, then open coin charging when linked.
  static Future<void> handlePromoButtonTap(
    BuildContext context,
    Advertisement advertisement,
    UserViewModel vm, {
    VoidCallback? onBeforeNavigate,
  }) async {
    _trackClick(vm, advertisement);
    if (advertisement.opensCounselorProfile) {
      await _openLinkedCounselorProfile(
        context,
        advertisement,
        vm,
        onBeforeNavigate: onBeforeNavigate,
      );
      return;
    }
    final action = advertisement.ctaAction;
    final linked = advertisement.resolveLinkedCoupon(vm.couponBanners);

    if (_isCoinChargeAction(action) ||
        _isSaveCouponAction(action) ||
        _hasLinkableCoupon(advertisement, linked)) {
      if (_hasLinkableCoupon(advertisement, linked)) {
        final saved = await _ensureLinkedCouponInWallet(
          context,
          advertisement,
          vm,
          linked,
          showSuccessMessage: false,
        );
        if (!saved) return;
      }

      onBeforeNavigate?.call();
      await Future<void>.delayed(Duration.zero);

      final couponForCharge =
          _resolveLinkedCouponForCharge(advertisement, vm, linked);
      if (couponForCharge != null) {
        await Get.to(
          () => CoinChargingScreen(
            couponBanner: couponForCharge,
            sourceAdvertisementId: advertisement.id,
          ),
        );
      } else {
        await Get.to(() => CoinChargingScreen());
      }
      return;
    }

    final url = advertisement.externalLink;
    if (url != null && url.isNotEmpty) {
      final uri = Uri.tryParse(url);
      if (uri != null && await canLaunchUrl(uri)) {
        onBeforeNavigate?.call();
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  /// Legacy single-tap entry (fallback); promo UIs should use body/button handlers.
  static Future<void> handleTap(
    BuildContext context,
    Advertisement advertisement,
    UserViewModel vm, {
    VoidCallback? onBeforeNavigate,
  }) async {
    if (advertisement.opensCounselorProfile) {
      await handlePromoButtonTap(
        context,
        advertisement,
        vm,
        onBeforeNavigate: onBeforeNavigate,
      );
      return;
    }
    _trackClick(vm, advertisement);
    final action = advertisement.ctaAction;

    if (_isCoinChargeAction(action) || _isSaveCouponAction(action)) {
      await handlePromoButtonTap(
        context,
        advertisement,
        vm,
        onBeforeNavigate: onBeforeNavigate,
      );
      return;
    }

    final url = advertisement.externalLink;
    if (url != null && url.isNotEmpty) {
      final uri = Uri.tryParse(url);
      if (uri != null && await canLaunchUrl(uri)) {
        onBeforeNavigate?.call();
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }
}
