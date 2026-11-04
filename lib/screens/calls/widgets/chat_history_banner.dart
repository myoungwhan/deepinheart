import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class ChatHistoryBanner extends StatelessWidget {
  const ChatHistoryBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: context.themed(
          Colors.blue.shade50,
          Colors.blue.shade900.withOpacity(0.3),
        ),
        border: Border(
          bottom: BorderSide(
            color: context.themed(Colors.blue.shade100, darkBorderColor),
          ),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.history,
            color: context.themed(Colors.blue.shade700, Colors.blue.shade200),
            size: 20.w,
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: CustomText(
              text: 'Viewing chat history - This conversation has ended'.tr,
              fontSize: FontConstants.font_13,
              weight: FontWeightConstants.medium,
              color: context.themed(Colors.blue.shade700, Colors.blue.shade200),
            ),
          ),
        ],
      ),
    );
  }
}
