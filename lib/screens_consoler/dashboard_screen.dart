import 'dart:async';

import 'package:deepinheart/Controller/Model/counselor_dashboard_model.dart';
import 'package:deepinheart/Controller/Viewmodel/counselor_appointment_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/setting_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/config/string_constants.dart';
import 'package:http/http.dart' as http;
import 'package:deepinheart/screens_consoler/notices_contact/notices_contact_screen.dart';
import 'package:deepinheart/screens_consoler/widgets/fav_clients/fav_clients.dart';
import 'package:deepinheart/screens_consoler/widgets/notification_icon_widget.dart';
import 'package:deepinheart/screens_consoler/widgets/feedback/custom_feednack.dart';
import 'package:deepinheart/screens_consoler/widgets/notification_settings/notification_settings.dart';
import 'package:deepinheart/services/counselor_waiting_alert_service.dart';
import 'package:deepinheart/services/locale_currency.dart';
import 'package:deepinheart/screens_consoler/revenues/revenue_formatters.dart';
import 'package:deepinheart/views/consuler_custom_nav_bar.dart';
import 'package:deepinheart/views/root_tab_exit_scope.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'widgets/sessions_card.dart';
import 'widgets/revenue_card.dart';
import 'widgets/scheduled_sessions_card.dart';
import 'widgets/rating_card.dart';
import 'widgets/consultation_management/consultation_management_view.dart';
import 'models/dashboard_data.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  _DashboardScreenState createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver {
  bool isConsultationRoomActive = true;
  TimePeriod selectedTimePeriod = TimePeriod.day;
  late DashboardData dashboardData;
  Timer? _backgroundRefreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    dashboardData = DashboardData.sample();
    // Initialize consultation room status from user model
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final userViewModel = context.read<UserViewModel>();
      final isAvailable = userViewModel.userModel?.data.isAvailable ?? true;
      if (mounted) {
        setState(() {
          isConsultationRoomActive = isAvailable;
        });
      }
      userViewModel.callConsulerDashboardData();
      final counselorId = userViewModel.userModel?.data.id;
      if (counselorId != null && counselorId > 0) {
        CounselorWaitingAlertService.startListeningForCounselor(counselorId);
      }
    });

    // Start background refresh timer (every 30 seconds)
    _backgroundRefreshTimer = Timer.periodic(Duration(seconds: 30), (timer) {
      if (mounted) {
        _silentRefresh();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _backgroundRefreshTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      // Refresh Reservation + stats when returning to the app / dashboard.
      context.read<UserViewModel>().refreshCounselorHomeAfterConsultation(
        scheduleRetries: false,
      );
    }
  }

  // Silent refresh without loading indicators
  Future<void> _silentRefresh() async {
    if (!mounted) return;
    await context.read<UserViewModel>().callConsulerDashboardData();
    if (!mounted) return;
    context.read<CounselorAppointmentProvider>().fetchAppointmentsSilently(
      context,
    );
  }

  Future<void> _refreshDashboard() async {
    await context.read<UserViewModel>().callConsulerDashboardData();
    if (!mounted) return;
    await context.read<CounselorAppointmentProvider>().fetchAppointments(
      context,
    );
    if (!mounted) return;
    await context.read<SettingProvider>().fetchSettings(context);
  }

  /// Get formatted revenue value based on selected time period
  String _getRevenueValue(
    CounselorDashboardData? apiData,
    TimePeriod period,
    SettingProvider settingProvider,
  ) {
    if (apiData == null) {
      return dashboardData.revenue.getFormattedRevenue(period);
    }

    num revenueAmount;
    switch (period) {
      case TimePeriod.day:
        revenueAmount = apiData.revenue.daily;
        break;
      case TimePeriod.week:
        revenueAmount = apiData.revenue.weekly;
        break;
      case TimePeriod.month:
        revenueAmount = apiData.revenue.monthly;
        break;
    }

    if (LocaleCurrency.isUsdLocale) {
      final usdAmount = settingProvider.krwToUsd(revenueAmount);
      if (usdAmount != null) return RevenueFormatters.formatMoney(usdAmount);
    }

    return '$appCurrency ${revenueAmount.toStringAsFixed(0)}';
  }

  /// Get change percentage and comparison text based on selected time period
  String _getChangePercentage(
    CounselorDashboardData? apiData,
    TimePeriod period,
  ) {
    if (apiData == null) {
      return '+${dashboardData.revenue.changePercentage}% ${"vs Yesterday".tr}';
    }

    num changeValue;
    String comparisonText;
    switch (period) {
      case TimePeriod.day:
        changeValue = apiData.revenue.dailyVsYesterday;
        comparisonText = "vs Yesterday".tr;
        break;
      case TimePeriod.week:
        changeValue = apiData.revenue.weeklyVsLastWeek;
        comparisonText = "vs Last Week".tr;
        break;
      case TimePeriod.month:
        changeValue = apiData.revenue.monthlyVsLastMonth;
        comparisonText = "vs Last Month".tr;
        break;
    }

    final sign = changeValue >= 0 ? '+' : '';
    return '$sign${changeValue.toStringAsFixed(0)}% $comparisonText';
  }

  @override
  Widget build(BuildContext context) {
    return RootTabExitScope(
      child: Scaffold(
      backgroundColor: context.themed(Colors.white, darkScaffoldColor),
      appBar: appbar(),
      bottomNavigationBar: ConsulerCustomBottomNav(0),
      body: RefreshIndicator(
        onRefresh: _refreshDashboard,
        child: Container(
          width: double.infinity,
          height: double.infinity,
          padding: EdgeInsets.all(16.w),
          child: SingleChildScrollView(
            physics: AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Consumer<UserViewModel>(
                  builder: (context, userViewModel, _) {
                    return _buildApprovalBanner(context, userViewModel);
                  },
                ),
                // Dashboard Grid
                Consumer2<UserViewModel, SettingProvider>(
                  builder: (context, userViewModel, settingProvider, child) {
                    final apiData = userViewModel.counselorDashboard;

                    return GridView.count(
                      crossAxisCount: 2,
                      crossAxisSpacing: 13.w,
                      mainAxisSpacing: 13.h,
                      shrinkWrap: true,
                      physics: NeverScrollableScrollPhysics(),
                      childAspectRatio: 1.1,
                      children: [
                        // Today's Sessions Card
                        SessionsCard(
                          sessionCount:
                              apiData?.todaySession.toString() ??
                              dashboardData.sessions.todayCount.toString(),
                          totalTime:
                              apiData?.todaySessionTime ??
                              '${"Total".tr} ${dashboardData.sessions.totalTime}',
                          isOnline: dashboardData.sessions.isOnline,
                          onTap: () {
                            // Handle sessions card tap
                            _showSessionsDetails();
                          },
                        ),

                        // Revenue Card with Time Period Selector
                        RevenueCard(
                          revenue: _getRevenueValue(
                            apiData,
                            selectedTimePeriod,
                            settingProvider,
                          ),
                          changePercentage: _getChangePercentage(
                            apiData,
                            selectedTimePeriod,
                          ),
                          selectedPeriod: selectedTimePeriod,
                          onPeriodChanged: (period) {
                            setState(() {
                              selectedTimePeriod = period;
                            });
                          },
                          onTap: () {
                            // Handle revenue card tap
                            _showRevenueDetails();
                          },
                        ),

                        // Scheduled Sessions Card
                        ScheduledSessionsCard(
                          currentSessions:
                              apiData?.weeklySession.toString() ??
                              dashboardData.scheduledSessions.currentSessions
                                  .toString(),
                          totalSessions:
                              dashboardData.scheduledSessions.totalSessions
                                  .toString(),
                          nextSessionTime:
                              dashboardData.scheduledSessions.nextSessionTime,
                          onTap: () {
                            // Handle scheduled sessions card tap
                            _showScheduledSessionsDetails();
                          },
                        ),

                        // Rating Card
                        RatingCard(
                          rating: (apiData?.rating ??
                                  dashboardData.rating.averageRating)
                              .toDouble()
                              .toStringAsFixed(1),
                          totalReviews:
                              apiData?.rating_count.toString() ??
                              dashboardData.rating.totalReviews.toString(),
                          onTap: () {
                            // Handle rating card tap
                            _showRatingDetails();
                          },
                        ),
                      
                      ],
                    );
                  },
                ),

                UIHelper.verticalSpaceMd,

                // Consultation Management View
                Container(
                  width: Get.width,
                  child: ConsultationManagementView(),
                ),

                UIHelper.verticalSpaceSm,

                // Feedback View
                Container(width: Get.width, child: CustomFeednack()),

                UIHelper.verticalSpaceSm,

                // Favorite Clients View
                Container(width: Get.width, child: FavClients()),

                UIHelper.verticalSpaceSm,

                // Notification Settings View
                Container(width: Get.width, child: NotificationSettings()),

                UIHelper.verticalSpaceSm,

                Material(
                  color: context.surfaceColor,
                  borderRadius: BorderRadius.circular(12.r),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12.r),
                    onTap: () => Get.to(() => const NoticesContactScreen()),
                    child: Container(
                      width: Get.width,
                      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: context.borderThemeColor(const Color(0xFFE5E7EB)),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.campaign_outlined, color: primaryColor),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: CustomText(
                              text: 'Notices & Contact Us'.tr,
                              fontSize: FontConstants.font_16,
                              weight: FontWeightConstants.medium,
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            color: context.textSecondaryColor(Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }

  Widget _buildApprovalBanner(
    BuildContext context,
    UserViewModel userViewModel,
  ) {
    final data = userViewModel.userModel?.data;
    final status = (data?.approvalStatus ?? '').trim().toLowerCase();
    if (status.isEmpty || status == 'approve') {
      return const SizedBox.shrink();
    }

    final reason = (data?.approvalReason ?? '').trim();
    late final String title;
    late final Color bg;
    late final Color border;
    late final Color iconColor;

    if (status == 'reject') {
      title = 'Application rejected'.tr;
      bg = const Color(0xFFFEF2F2);
      border = const Color(0xFFFECACA);
      iconColor = const Color(0xFFDC2626);
    } else if (status == 'hold') {
      title = 'Application on hold'.tr;
      bg = const Color(0xFFFFFBEB);
      border = const Color(0xFFFDE68A);
      iconColor = const Color(0xFFD97706);
    } else {
      // pending or unknown
      title = 'Awaiting admin approval'.tr;
      bg = const Color(0xFFEFF6FF);
      border = const Color(0xFFBFDBFE);
      iconColor = const Color(0xFF2563EB);
    }

    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(14.w),
        decoration: BoxDecoration(
          color: context.isDark ? bg.withOpacity(0.15) : bg,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, color: iconColor, size: 22.w),
            SizedBox(width: 10.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomText(
                    text: title,
                    fontSize: FontConstants.font_14,
                    weight: FontWeightConstants.semiBold,
                    color: context.themed(Colors.black87, Colors.white),
                  ),
                  if (status == 'reject' || status == 'hold') ...[
                    SizedBox(height: 6.h),
                    CustomText(
                      text: reason.isNotEmpty
                          ? reason
                          : 'No reason provided'.tr,
                      fontSize: FontConstants.font_13,
                      weight: FontWeightConstants.regular,
                      color: context.textSecondaryColor(Colors.black87),
                    ),
                  ] else ...[
                    SizedBox(height: 6.h),
                    CustomText(
                      text:
                          'You can start counseling activities normally after admin approval.'
                              .tr,
                      fontSize: FontConstants.font_13,
                      weight: FontWeightConstants.regular,
                      color: context.textSecondaryColor(Colors.black87),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _counselorDisplayName(UserViewModel userViewModel) {
    final data = userViewModel.userModel?.data;
    final nickname = data?.nickName.trim() ?? '';
    if (nickname.isNotEmpty) return nickname;
    final name = data?.name.trim() ?? '';
    if (name.isNotEmpty) return name;
    return 'Counselor Dashboard'.tr;
  }

  PreferredSize appbar() {
    return PreferredSize(
      preferredSize: Size.fromHeight(120.h),
      child: Container(
        height: 120.h,
        decoration: BoxDecoration(
          color: context.surfaceColor,
          boxShadow: [
            BoxShadow(
              color: Color(0x0C000000),
              blurRadius: 2,
              offset: Offset(0, 1),
              spreadRadius: 0,
            ),
          ],
        ),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Title
                Expanded(
                  flex: 2,
                  child: Consumer<UserViewModel>(
                    builder: (context, userViewModel, _) {
                      return CustomText(
                        text: _counselorDisplayName(userViewModel),
                        height: 1.2,
                        fontSize: FontConstants.font_18,
                        weight: FontWeightConstants.bold,
                      );
                    },
                  ),
                ),

                // Consultation Room Text and Switch
                Expanded(
                  flex: 3,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      CustomText(
                        text: 'Consultation\nRoom'.tr,
                        color: context.textSecondaryColor(Color(0xFF4A5462)),
                      ),
                      SizedBox(width: 12.w),

                      // Switch Button
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            isConsultationRoomActive =
                                !isConsultationRoomActive;
                          });
                          _updateAvailability();
                        },
                        child: AnimatedContainer(
                          duration: Duration(milliseconds: 200),
                          width: 46.w,
                          height: 26.h,
                          decoration: BoxDecoration(
                            color:
                                isConsultationRoomActive
                                    ? primaryColorConsulor
                                    : context.themed(
                                      Color(0xFFE5E7EB),
                                      darkBorderColor,
                                    ),
                            borderRadius: BorderRadius.circular(9999),
                          ),
                          child: Stack(
                            children: [
                              AnimatedPositioned(
                                duration: Duration(milliseconds: 200),
                                left: isConsultationRoomActive ? 22.w : 2.w,
                                top: 2.h,
                                child: Container(
                                  width: 20.w,
                                  height: 20.h,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(9999),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.1),
                                        blurRadius: 4,
                                        offset: Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      SizedBox(width: 12.w),

                      // Notification Icon with Badge
                      NotificationIconWidget(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showSessionsDetails() {
    // TODO: Navigate to sessions details screen
    print('Sessions details tapped');
  }

  void _showRevenueDetails() {
    // TODO: Navigate to revenue details screen
    print('Revenue details tapped');
  }

  void _showScheduledSessionsDetails() {
    // TODO: Navigate to scheduled sessions details screen
    print('Scheduled sessions details tapped');
  }

  void _showRatingDetails() {
    // TODO: Navigate to rating details screen
    print('Rating details tapped');
  }

  /// Update counselor availability status
  Future<void> _updateAvailability() async {
    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final token = userViewModel.userModel?.data.token;
      final counselorId = userViewModel.userModel?.data.id;

      if (token == null || token.isEmpty || counselorId == null) {
        debugPrint('Cannot update availability: Missing token or counselor ID');
        return;
      }

      final request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiEndPoints.UPDATE_IS_AVAILABLE),
      );

      request.headers['Authorization'] = 'Bearer $token';
      request.fields['counselor_id'] = counselorId.toString();
      request.fields['is_available'] = isConsultationRoomActive ? '1' : '0';

      final response = await request.send();

      if (response.statusCode == 200 || response.statusCode == 201) {
        final responseBody = await response.stream.bytesToString();
        debugPrint('✅ Availability updated successfully: $responseBody');
        // Keep local user model in sync so UI / next open reflects the switch.
        final current = userViewModel.userModel;
        if (current != null) {
          current.data.isAvailable = isConsultationRoomActive;
        }
        UIHelper.showBottomFlash(
          context,
          title: 'Success',
          message:
              isConsultationRoomActive
                  ? 'Consultation room is now open.'.tr
                  : 'Consultation room is now closed.'.tr,
          isError: false,
        );
      } else {
        final responseBody = await response.stream.bytesToString();
        debugPrint(
          '❌ Failed to update availability: ${response.statusCode} - $responseBody',
        );
        // Revert the state on failure
        setState(() {
          isConsultationRoomActive = !isConsultationRoomActive;
        });
      }
    } catch (e) {
      debugPrint('❌ Error updating availability: $e');
      // Revert the state on error
      setState(() {
        isConsultationRoomActive = !isConsultationRoomActive;
      });
    }
  }
}
