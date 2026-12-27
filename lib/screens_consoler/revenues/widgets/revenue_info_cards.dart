import 'package:deepinheart/Controller/Viewmodel/setting_provider.dart';
import 'package:deepinheart/screens_consoler/revenues/revenue_formatters.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class RevenueInfoCards extends StatelessWidget {
  const RevenueInfoCards({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingProvider>(
      builder: (context, settingProvider, _) {
        final coinRate = settingProvider.coinPricePerUnit;
        final formattedCoinRate = RevenueFormatters.formatMoney(coinRate);
        final feePercent = settingProvider.withdrawalFeePercent;
        final formattedMinCoins = NumberFormat('#,###').format(
          settingProvider.minWithdrawalCoins,
        );
        final guideLines = settingProvider.settlementGuideLines();

        return Column(
          children: [
            _InfoCard(
              title: 'Conversion Info'.tr,
              children: [
                _InfoRow(
                  text: '1 Coin Rate'.tr,
                  value: formattedCoinRate,
                ),
                UIHelper.verticalSpaceSm,
                _InfoRow(text: 'Withdrawal fee'.tr, value: '$feePercent%'),
                UIHelper.verticalSpaceSm,
                _InfoRow(
                  text: 'Min. Withdrawal'.tr,
                  value: '$formattedMinCoins ${'Coins'.tr}',
                ),
              ],
            ),
            UIHelper.verticalSpaceMd,
            _InfoCard(
              title: 'Settlement Guide'.tr,
              showInfoIcon: true,
              children: [
                for (final line in guideLines) _GuideRow(text: line),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _InfoCard extends StatelessWidget {
  final String title;
  final bool showInfoIcon;
  final List<Widget> children;

  const _InfoCard({
    required this.title,
    required this.children,
    this.showInfoIcon = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(17.w),
      decoration: ShapeDecoration(
        color: context.surfaceColor,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: context.borderThemeColor()),
          borderRadius: BorderRadius.circular(16.r),
        ),
        shadows: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (showInfoIcon) ...[
                Icon(
                  Icons.info_outline,
                  size: 20.sp,
                  color: context.themed(const Color(0xFF111726), Colors.white),
                ),
                SizedBox(width: 8.w),
              ],
              CustomText(
                text: title,
                fontSize: FontConstants.font_18,
                weight: FontWeightConstants.semiBold,
                color: context.themed(const Color(0xFF111726), Colors.white),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          ...children,
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String text;
  final String value;

  const _InfoRow({required this.text, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: CustomText(
            text: text,
            fontSize: FontConstants.font_14,
            color: context.textSecondaryColor(const Color(0xFF4A5462)),
          ),
        ),
        CustomText(
          text: value,
          fontSize: FontConstants.font_14,
          weight: FontWeightConstants.medium,
          color: context.themed(const Color(0xFF111726), Colors.white),
        ),
      ],
    );
  }
}

class _GuideRow extends StatelessWidget {
  final String text;

  const _GuideRow({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 8.h),
            child: Container(
              width: 6.w,
              height: 6.w,
              decoration: const BoxDecoration(
                color: Color(0xFF9CA2AF),
                shape: BoxShape.circle,
              ),
            ),
          ),
          UIHelper.horizontalSpaceSm,
          Expanded(
            child: CustomText(
              text: text,
              fontSize: FontConstants.font_14,
              color: context.textSecondaryColor(const Color(0xFF4A5462)),
            ),
          ),
        ],
      ),
    );
  }
}
