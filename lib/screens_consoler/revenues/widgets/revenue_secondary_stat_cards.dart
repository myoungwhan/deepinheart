import 'package:deepinheart/screens_consoler/revenues/revenue_formatters.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class RevenueSecondaryStatCards extends StatelessWidget {
  final int lastMonthCoins;
  final int averageSessionMinutes;
  final int totalConsultations;

  const RevenueSecondaryStatCards({
    super.key,
    required this.lastMonthCoins,
    required this.averageSessionMinutes,
    required this.totalConsultations,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 88.h,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _StatCard(
            label: 'Last Month'.tr,
            value: RevenueFormatters.formatCoins(lastMonthCoins),
            subtitle: 'Coins earned'.tr,
            icon: Icons.calendar_today_outlined,
            iconBg: const Color(0xFFDBEAFE),
            iconColor: const Color(0xFF2563EB),
          ),
          SizedBox(width: 16.w),
          _StatCard(
            label: 'Avg. Session'.tr,
            value: '$averageSessionMinutes ${'min'.tr}',
            subtitle: 'Per consultation'.tr,
            icon: Icons.access_time,
            iconBg: const Color(0xFFF0FDF4),
            iconColor: const Color(0xFF16A34A),
          ),
          SizedBox(width: 16.w),
          _StatCard(
            label: 'Total Clients'.tr,
            value: RevenueFormatters.formatCoins(totalConsultations),
            subtitle: 'Consultations'.tr,
            icon: Icons.people_outline,
            iconBg: const Color(0xFFFFEDD5),
            iconColor: const Color(0xFFEA580C),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;

  const _StatCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 160.w,
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: context.borderThemeColor(const Color(0xFFE5E7EB)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 1,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CustomText(
                  text: label,
                  fontSize: FontConstants.font_12,
                  color: context.textSecondaryColor(const Color(0xFF4B5563)),
                ),
                SizedBox(height: 2.h),
                CustomText(
                  text: value,
                  fontSize: FontConstants.font_14,
                  weight: FontWeightConstants.bold,
                  color: context.themed(const Color(0xFF111827), Colors.white),
                ),
                CustomText(
                  text: subtitle,
                  fontSize: FontConstants.font_12,
                  color: context.textSecondaryColor(const Color(0xFF6B7280)),
                ),
              ],
            ),
          ),
          Container(
            width: 32.w,
            height: 32.w,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Icon(icon, size: 16.sp, color: iconColor),
          ),
        ],
      ),
    );
  }
}
