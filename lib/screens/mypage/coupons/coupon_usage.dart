import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class CouponUsage extends StatefulWidget {
  @override
  _CouponUsageState createState() => _CouponUsageState();
}

class _CouponUsageState extends State<CouponUsage> {
  bool isExpanded = false;
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: Get.width,
      child: InkWell(
        onTap: () {
          setState(() {
            isExpanded = !isExpanded;
          });
        },
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: CustomText(
                        text: "How to use coupons".tr,
                        weight: FontWeightConstants.medium,
                        fontSize: FontConstants.font_16,
                      ),
                    ),
                    UIHelper.horizontalSpaceSm,
                    Icon(
                      isExpanded ? Icons.arrow_upward : Icons.arrow_downward,
                    ),
                  ],
                ),
                isExpanded
                    ? Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CustomText(
                            text:
                                "1. Touching the body of the coupon saves it to the coupon box on my page."
                                    .tr,
                            fontSize: FontConstants.font_14,
                          ),
                          SizedBox(height: 8),
                          CustomText(
                            text:
                                "2. Select the desired coupon from the list of available coupons."
                                    .tr,
                            fontSize: FontConstants.font_14,
                          ),
                          SizedBox(height: 8),
                          CustomText(
                            text:
                                '3. Touching "Use" button takes you to the coin charging page.'
                                    .tr,
                            fontSize: FontConstants.font_14,
                          ),
                          SizedBox(height: 8),
                          CustomText(
                            text:
                                "4. When you charge the coin, a discount is applied based on a fixed amount or a discount rate."
                                    .tr,
                            fontSize: FontConstants.font_14,
                          ),
                          SizedBox(height: 8),
                          CustomText(
                            text:
                                '5. "Multiple Uses" allows you to use it multiple times.'
                                    .tr,
                            fontSize: FontConstants.font_14,
                          ),
                        ],
                      ),
                    )
                    : Container(height: 0.0),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
