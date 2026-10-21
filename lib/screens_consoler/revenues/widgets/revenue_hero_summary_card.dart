import 'package:deepinheart/screens_consoler/revenues/revenue_formatters.dart';
import 'package:deepinheart/views/app_icons.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

class RevenueHeroSummaryCard extends StatelessWidget {
  final int accumulatedCoins;
  final num accumulatedKrw;
  final int thisMonthCoins;
  final int withdrawableCoins;
  final int pendingCoins;

  const RevenueHeroSummaryCard({
    super.key,
    required this.accumulatedCoins,
    required this.accumulatedKrw,
    required this.thisMonthCoins,
    required this.withdrawableCoins,
    required this.pendingCoins,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20.r),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3B82F6), Color(0xFF2563EB)],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 15,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomText(
                      text: 'Total Accumulated'.tr,
                      fontSize: FontConstants.font_12,
                      color: const Color(0xFFDBEAFE),
                    ),
                    SizedBox(height: 4.h),
                    CustomText(
                      text:
                          '${RevenueFormatters.formatCoins(accumulatedCoins)} ${'Coins'.tr}',
                      fontSize: FontConstants.font_24,
                      weight: FontWeightConstants.bold,
                      color: Colors.white,
                    ),
                    SizedBox(height: 4.h),
                    CustomText(
                      text: '≈ ${RevenueFormatters.formatKrw(accumulatedKrw)}',
                      fontSize: FontConstants.font_12,
                      color: const Color(0xFFDBEAFE),
                    ),
                  ],
                ),
              ),
              Container(
                width: 40.w,
                height: 40.w,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: SvgPicture.asset(
                    AppIcons.revenueWalletsvg,
                    width: 20.w,
                    height: 20.w,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          Container(
            padding: EdgeInsets.only(top: 13.h),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _HeroStatColumn(
                    label: 'This Month'.tr,
                    value: RevenueFormatters.formatCoins(thisMonthCoins),
                  ),
                ),
                Expanded(
                  child: _HeroStatColumn(
                    label: 'Withdrawable'.tr,
                    value: RevenueFormatters.formatCoins(withdrawableCoins),
                  ),
                ),
                Expanded(
                  child: _HeroStatColumn(
                    label: 'Pending'.tr,
                    value: RevenueFormatters.formatCoins(pendingCoins),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStatColumn extends StatelessWidget {
  final String label;
  final String value;

  const _HeroStatColumn({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomText(
          text: label,
          fontSize: FontConstants.font_12,
          color: const Color(0xFFDBEAFE),
        ),
        SizedBox(height: 4.h),
        CustomText(
          text: value,
          fontSize: FontConstants.font_16,
          weight: FontWeightConstants.semiBold,
          color: Colors.white,
        ),
      ],
    );
  }
}
