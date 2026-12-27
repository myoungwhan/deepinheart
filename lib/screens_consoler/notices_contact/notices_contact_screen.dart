import 'package:deepinheart/screens/mypage/announcements/announcements_screen.dart';
import 'package:deepinheart/screens/mypage/customer_service/customer_service_screen.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_appbar.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Counselor hub: admin notices + Contact Us (inquiries).
class NoticesContactScreen extends StatelessWidget {
  const NoticesContactScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: context.isDark ? bgColordark : bgColor,
        appBar: customAppBar(
          title: 'Notices & Contact Us'.tr,
          isLogo: false,
          centerTitle: false,
          action: [Container()],
        ),
        body: Column(
          children: [
            Material(
              color: context.surfaceColor,
              child: TabBar(
                labelColor: primaryColor,
                unselectedLabelColor: context.textSecondaryColor(
                  const Color(0xFF6B7280),
                ),
                indicatorColor: primaryColor,
                indicatorWeight: 2.5,
                labelStyle: TextStyle(
                  fontSize: FontConstants.font_14,
                  fontWeight: FontWeightConstants.semiBold,
                ),
                unselectedLabelStyle: TextStyle(
                  fontSize: FontConstants.font_14,
                  fontWeight: FontWeightConstants.medium,
                ),
                tabs: [
                  Tab(text: 'Notices'.tr),
                  Tab(text: 'Contact Us'.tr),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: const [
                  AnnouncementsScreen(embedded: true),
                  CustomerServiceScreen(embedded: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
