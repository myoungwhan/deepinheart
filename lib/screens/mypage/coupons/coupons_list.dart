import 'package:deepinheart/Controller/Model/coupon_banner_model.dart';
import 'package:deepinheart/Controller/Model/registered_coupon_model.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/screens/mypage/coins/coin_charging_screen.dart';
import 'package:deepinheart/screens/mypage/coupons/coupon_card.dart';
import 'package:deepinheart/screens/mypage/coupons/coupon_usage.dart';
import 'package:deepinheart/views/app_icons.dart';
import 'package:deepinheart/views/multiple_uses_badge.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

class CouponsList extends StatefulWidget {
  final bool isExpired;
  CouponsList({Key? key, required this.isExpired}) : super(key: key);

  @override
  State<CouponsList> createState() => _CouponsListState();
}

class _CouponsListState extends State<CouponsList> {
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCoupons());
  }

  Future<void> _loadCoupons() async {
    final userViewModel = context.read<UserViewModel>();
    await userViewModel.fetchBannersAndCoupons();
    await userViewModel.fetchRegisteredCoupons();
    userViewModel.refreshRegisteredCouponPartition();
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _onRefresh() async {
    final userViewModel = context.read<UserViewModel>();
    await userViewModel.fetchRegisteredCoupons();
    userViewModel.refreshRegisteredCouponPartition();
  }

  Color getColorForCouponScope(String couponScope) {
    switch (couponScope) {
      case 'coin_discount':
        return primaryColor;
      default:
        return Color(0xffA855F7);
    }
  }

  String getTypeLabelForCouponScope(String couponScope) {
    switch (couponScope) {
      case 'coin_discount':
        return 'Coin discount'.tr;
      default:
        return 'Coupon'.tr;
    }
  }

  CouponBanner _resolveCouponBanner(
    UserViewModel vm,
    RegisteredCoupon registration,
  ) {
    final embedded = registration.couponBanner;
    for (final banner in vm.couponBanners) {
      if (banner.id == embedded.id) {
        return banner;
      }
    }
    return embedded;
  }

  bool _showMultipleUses(
    UserViewModel vm,
    RegisteredCoupon registration,
    CouponBanner coupon,
  ) {
    return resolveMultipleUsesForRegisteredCoupon(
      registrationAllowsMultiple:
          registration.allowMultipleDiscountUsesPerUser,
      couponBannerId: coupon.id,
      advertisements: vm.advertisements,
    );
  }

  Future<void> _confirmDeleteCoupon(
    BuildContext context,
    UserViewModel userViewModel,
    int registeredCouponId,
  ) async {
    UIHelper.showDialogOk(
      context,
      title: 'Delete coupon?'.tr,
      message: 'This expired coupon will be removed from your list.'.tr,
      confirmText: 'Delete'.tr,
      cancelText: 'Cancel'.tr,
      onConfirm: () async {
        Get.back();
        final result =
            await userViewModel.deleteRegisteredCoupon(registeredCouponId);
        if (!context.mounted) return;
        if (result['success'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                (result['message']?.toString().isNotEmpty == true)
                    ? result['message'].toString()
                    : 'Coupon removed successfully'.tr,
              ),
            ),
          );
        } else {
          UIHelper.showDialogOk(
            context,
            title: 'Failed to delete coupon'.tr,
            message: (result['message']?.toString().isNotEmpty == true)
                ? result['message'].toString()
                : 'Failed to delete coupon'.tr,
            onOk: () {},
            onOkAction: () => Get.back(),
          );
        }
      },
    );
  }

  Widget _buildEmptyState({
    required bool showExpiredTabHint,
    required bool showSaveFromHomeHint,
  }) {
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        children: [
          Text(
            widget.isExpired
                ? 'No expired coupons'.tr
                : 'No coupons available'.tr,
            style: TextStyle(fontSize: 16, color: Colors.grey),
            textAlign: TextAlign.center,
          ),
          if (showSaveFromHomeHint) ...[
            UIHelper.verticalSpaceSm,
            Text(
              'Save coupons from home promotion banners to see them here.'.tr,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
          if (showExpiredTabHint) ...[
            UIHelper.verticalSpaceSm,
            Text(
              'Check the Expired Coupons tab for coupons that have passed their end date.'
                  .tr,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: Get.width,
      padding: EdgeInsets.all(15),
      child: Consumer<UserViewModel>(
        builder: (context, userViewModel, child) {
          if (_isLoading) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              ),
            );
          }

          final coupons =
              widget.isExpired
                  ? userViewModel.usedAndExpiredCoupons
                  : userViewModel.registeredCoupons;
          final showExpiredTabHint = !widget.isExpired &&
              coupons.isEmpty &&
              userViewModel.usedAndExpiredCoupons.isNotEmpty;
          final showSaveFromHomeHint = !widget.isExpired &&
              coupons.isEmpty &&
              userViewModel.usedAndExpiredCoupons.isEmpty;

          return RefreshIndicator(
            onRefresh: _onRefresh,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                children: [
                  if (coupons.isEmpty)
                    _buildEmptyState(
                      showExpiredTabHint: showExpiredTabHint,
                      showSaveFromHomeHint: showSaveFromHomeHint,
                    )
                  else
                    ...coupons.map((registeredCoupon) {
                      final coupon = _resolveCouponBanner(
                        userViewModel,
                        registeredCoupon,
                      );
                      final couponName =
                          registeredCoupon.resolvedCouponName(coupon);
                      final couponIsExpired =
                          widget.isExpired || registeredCoupon.isExpired;
                      return Column(
                        children: [
                          CouponCard(
                            typeLabel: getTypeLabelForCouponScope(
                              coupon.couponScope,
                            ),
                            couponName: couponName,
                            title: coupon.displayDiscountLabel,
                            subtitle:
                                registeredCoupon.resolvedDescription(coupon),
                            expirationText:
                                registeredCoupon.formattedExpirationDate,
                            color: getColorForCouponScope(coupon.couponScope),
                            icon: AppIcons.coinhistorySvg,
                            isExpired: couponIsExpired,
                            showMultipleUses: _showMultipleUses(
                              userViewModel,
                              registeredCoupon,
                              coupon,
                            ),
                            onUse: couponIsExpired
                                ? null
                                : () {
                                  Get.to(
                                    () => CoinChargingScreen(
                                      couponBanner: coupon,
                                      sourceAdvertisementId:
                                          registeredCoupon.advertiseBanner?.id,
                                    ),
                                  );
                                },
                            onDelete: widget.isExpired
                                ? () => _confirmDeleteCoupon(
                                      context,
                                      userViewModel,
                                      registeredCoupon.id,
                                    )
                                : null,
                          ),
                          UIHelper.verticalSpaceSm,
                        ],
                      );
                    }),
                  UIHelper.verticalSpaceL,
                  CouponUsage(),
                  UIHelper.verticalSpaceMd,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
