import 'package:auto_size_text/auto_size_text.dart';
import 'package:deepinheart/screens/mypage/setting_screen.dart';
import 'package:deepinheart/screens_consoler/account/tab_views/change_password_view.dart';
import 'package:deepinheart/screens_consoler/account/tab_views/personal_view.dart';
import 'package:deepinheart/screens_consoler/account/tab_views/services/service_views.dart';
import 'package:deepinheart/screens_consoler/account/tab_views/upload_document_view.dart';
import 'package:deepinheart/screens_consoler/notices_contact/notices_contact_screen.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/consuler_custom_nav_bar.dart';
import 'package:deepinheart/views/root_tab_exit_scope.dart';
import 'package:deepinheart/views/custom_appbar.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/text_styles.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class AccountScreen extends StatefulWidget {
  /// 0 Personal Info, 1 Password, 2 Document, 3 Services
  final int initialTabIndex;

  const AccountScreen({Key? key, this.initialTabIndex = 0}) : super(key: key);

  @override
  _AccountScreenState createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen>
    with SingleTickerProviderStateMixin {
  TabController? _tabController;

  // Make listTags a getter so translations update when locale changes
  List<String> get listTags => [
    "Personal Info".tr,
    "Password".tr,
    "Document".tr,
    "Services".tr,
  ];

  @override
  void initState() {
    final tabCount = listTags.length;
    final initial = widget.initialTabIndex.clamp(0, tabCount - 1);
    _tabController = TabController(
      length: tabCount,
      vsync: this,
      initialIndex: initial,
    );
    super.initState();
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RootTabExitScope(
      child: Scaffold(
      backgroundColor: context.surfaceColor,
      appBar: customAppBar(
        title: 'Account Settings'.tr,
        action: [
          IconButton(
            icon: Icon(
              Icons.campaign_outlined,
              color: context.textPrimaryColor,
            ),
            tooltip: 'Notices & Contact Us'.tr,
            onPressed: () => Get.to(() => const NoticesContactScreen()),
          ),
          IconButton(
            icon: Icon(Icons.settings, color: context.textPrimaryColor),
            tooltip: 'Settings'.tr,
            onPressed: () async {
              await Get.to(
                () => const SettingScreen(
                  // Password is already a tab; notifications live on the dashboard.
                  hideChangePassword: true,
                  hideNotifications: true,
                ),
              );
              if (mounted) {
                setState(() {});
              }
            },
          ),
        ],
      ),
      bottomNavigationBar: ConsulerCustomBottomNav(3),
      body: Container(
        width: Get.width,
        height: Get.height,
        child: Column(
          children: [
            TabBar(
              controller: _tabController,
              automaticIndicatorColorAdjustment: false,
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: primaryColorConsulor,

              isScrollable: false,
              tabAlignment: TabAlignment.fill,
              unselectedLabelColor: Colors.grey,
              indicatorColor: primaryColorConsulor,
              dividerColor: context.borderThemeColor(borderColor),
              indicatorWeight: 2,
              labelStyle: textStyleRobotoRegular(
                weight: FontWeightConstants.medium,
                fontSize: FontConstants.font_12,
              ),
              unselectedLabelStyle: textStyleRobotoRegular(
                weight: FontWeightConstants.medium,
                fontSize: FontConstants.font_12,
              ),
              tabs: [
                for (var tag in listTags)
                  Tab(
                    child: AutoSizeText(
                      tag, // Already translated in listTags getter
                      textAlign: TextAlign.center,
                      maxFontSize: 12.0,
                      minFontSize: 10,
                    ),
                  ),
              ],
            ),

            Expanded(
              child: TabBarView(
                physics: NeverScrollableScrollPhysics(),
                children: [
                  PersonalView(),

                  ChangePasswordView(),
                  UploadDocumentView(),
                  ServiceViews(),
                ],
                controller: _tabController,
              ),
            ),
          ],
        ),
      ).paddingAll(15),
    ),
    );
  }
}
