import 'package:deepinheart/screens/mypage/coins/coin_charging_screen.dart';
import 'package:deepinheart/screens/search/search_screen.dart';
import 'package:deepinheart/views/app_icons.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:get/get.dart';

AppBar customAppBar({
  leading,
  title,
  elevation,
  color,
  centerTitle,
  ctx,
  action,
  bool isLogo = true,
}) {
  final showLogo = leading == null && isLogo;
  return AppBar(
    leadingWidth: showLogo ? 68 : null,
    leading:
        leading ??
        (isLogo
            ? Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                // No Hero here: every pushed screen has this logo, and the
                // shared tag made two logos fly/overlap during transitions.
                child: Image.asset(
                  AppIcons.simplelogo,
                  width: 44,
                  height: 44,
                  fit: BoxFit.contain,
                ),
              ),
            )
            : null),
    //: 40,
    // leading: Padding(
    //   padding: const EdgeInsets.only(left: 15),
    //   child: InkWell(
    //       onTap: () {
    //         Navigator.of(ctx).pop();
    //       },
    //       child: Icon(Icons.arrow_back)),
    // ),
    actions:
        action ??
        [
          GestureDetector(
            onTap: () {
              Get.to(() => const SearchScreen());
            },
            child: Image.asset(
              AppIcons.searchPng,
              width: 20,
              height: 20,
              color: Get.isDarkMode ? Colors.white : Color(0xFF4A5462),
            ),
          ),

          UIHelper.horizontalSpaceMd,
          GestureDetector(
            onTap: () {
              Get.to(() => CoinChargingScreen());
            },
            child: Image.asset(AppIcons.topupPng, width: 28, height: 28),
          ),
          UIHelper.horizontalSpaceSm,
        ],

    // backgroundColor: color ?? Colors.white,
    elevation: elevation ?? 1,
    centerTitle: centerTitle ?? true,
    surfaceTintColor: color ?? Colors.white,
    title: CustomText(
      text: title ?? "",
      fontSize: FontConstants.font_18,
      weight: FontWeightConstants.bold,
    ),
    // title: Text(
    //   AppName,
    //   style: textStylePopinsMiddle(color: Colors.red, fontSize: 18.0),
    // ),
    // actions: [],
  );
}
