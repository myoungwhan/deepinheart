import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class ChatEndedFooter extends StatelessWidget {
  const ChatEndedFooter({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: context.surfaceAltColor(Colors.grey[100]!),
        border: Border(
          top: BorderSide(color: context.borderThemeColor(Colors.grey.shade300)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: CustomText(
            text: 'This conversation has ended'.tr,
            fontSize: FontConstants.font_14,
            weight: FontWeightConstants.medium,
            color: context.textSecondaryColor(Colors.grey[600]!),
          ),
        ),
      ),
    );
  }
}
