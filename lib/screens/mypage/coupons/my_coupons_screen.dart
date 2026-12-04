import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/screens/mypage/coupons/coupons_list.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_appbar.dart';
import 'package:deepinheart/views/text_styles.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

class MyCouponsScreen extends StatefulWidget {
  const MyCouponsScreen({Key? key}) : super(key: key);

  @override
  _MyCouponsScreenState createState() => _MyCouponsScreenState();
}

class _MyCouponsScreenState extends State<MyCouponsScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  TabController? _tabController;
  List<String> listTags = ["Available Coupons".tr, "Expired Coupons".tr];

  void _refreshCouponPartition() {
    if (!mounted) return;
    context.read<UserViewModel>().refreshRegisteredCouponPartition();
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: listTags.length,
      vsync: this,
      initialIndex: 0,
    );
    _tabController!.addListener(_onTabChanged);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final userViewModel = context.read<UserViewModel>();
      userViewModel.fetchBannersAndCoupons();
      userViewModel.fetchRegisteredCoupons();
    });
  }

  void _onTabChanged() {
    if (_tabController == null || _tabController!.indexIsChanging) {
      return;
    }
    _refreshCouponPartition();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<UserViewModel>().fetchRegisteredCoupons();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabController?.removeListener(_onTabChanged);
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.themed(Colors.white, darkScaffoldColor),
      appBar: customAppBar(title: "My Coupons".tr),
      body: NestedScrollView(
        headerSliverBuilder: (context, bool innerBoxIsScrolle) {
          return [
            SliverAppBar(
              expandedHeight: 0,
              toolbarHeight: 0.0,
              floating: false,
              leadingWidth: 0,
              backgroundColor: context.themed(Colors.white, darkScaffoldColor),
              automaticallyImplyLeading: true,
              surfaceTintColor: context.themed(
                Colors.white,
                darkScaffoldColor,
              ),
              pinned: true,
              bottom: PreferredSize(
                preferredSize: Size.fromHeight(60),
                child: Container(
                  margin: EdgeInsets.symmetric(horizontal: 15),
                  decoration: BoxDecoration(
                    color: context.surfaceAltColor(Color(0xffEFF0F6)),
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    overlayColor: WidgetStatePropertyAll(Colors.transparent),
                    onTap: (ta) {
                      _refreshCouponPartition();
                      setState(() {});
                    },
                    dividerHeight: 0.0,
                    isScrollable: false,
                    indicatorSize: TabBarIndicatorSize.tab,
                    automaticIndicatorColorAdjustment: true,
                    indicator: BoxDecoration(
                      boxShadow: [],
                      borderRadius: BorderRadius.circular(25.0),
                      color: primaryColor,
                    ),
                    indicatorPadding: EdgeInsets.symmetric(
                      vertical: 5,
                      horizontal: 5,
                    ),
                    labelColor: Colors.white,
                    indicatorColor: Color(0xffF3F4F6),
                    labelStyle: textStylemontserratRegular(
                      fontSize: 13.0,
                      weight: fontWeightSemiBold,
                    ),
                    unselectedLabelColor: context.themed(
                      primaryColor,
                      darkTextSecondaryColor,
                    ),
                    unselectedLabelStyle: textStylemontserratRegular(
                      fontSize: 14.0,
                      weight: fontWeightSemiBold,
                    ),
                    tabs: [for (var tag in listTags) Tab(text: tag.tr)],
                  ),
                ),
              ),
            ),
          ];
        },
        body: TabBarView(
          controller: _tabController,
          children: [
            CouponsList(isExpired: false),
            CouponsList(isExpired: true),
          ],
        ),
      ),
    );
  }
}
