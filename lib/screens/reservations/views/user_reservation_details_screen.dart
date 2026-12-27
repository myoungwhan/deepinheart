import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:deepinheart/Controller/Model/reservation_model.dart';
import 'package:deepinheart/Controller/Viewmodel/booking_viewmodel.dart';
import 'package:deepinheart/Controller/Viewmodel/service_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/config/agora_config.dart';
import 'package:deepinheart/screens/calls/chat_screen.dart';
import 'package:deepinheart/screens/counselor/counselor_detail_screen.dart';
import 'package:deepinheart/screens/home/detail_screens/tarot_reading_screen.dart';
import 'package:deepinheart/screens/reservations/user_reservation_ui_helpers.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_booking_design_tokens.dart';
import 'package:deepinheart/utils/call_channel_helper.dart';
import 'package:deepinheart/utils/call_engine_selector.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_button.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

/// User reservation details full screen (Figma 510:1193).
class UserReservationDetailsScreen extends StatefulWidget {
  final Reservation reservation;
  final Appointment appointment;

  const UserReservationDetailsScreen({
    super.key,
    required this.reservation,
    required this.appointment,
  });

  @override
  State<UserReservationDetailsScreen> createState() =>
      _UserReservationDetailsScreenState();
}

class _UserReservationDetailsScreenState
    extends State<UserReservationDetailsScreen> {
  Timer? _countdownTimer;
  String _timeLeftLabel = '';
  bool _canJoin = false;

  @override
  void initState() {
    super.initState();
    _updateCountdownState(widget.appointment);
    _startCountdownTimer(widget.appointment);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final vm = context.read<BookingViewmodel>();
      vm.fetchReservations(status: 'upcoming');
      vm.fetchReservations(status: 'past');
    });
  }

  Appointment _resolveAppointment(BuildContext context) {
    try {
      final vm = context.read<BookingViewmodel>();
      return UserReservationUiHelpers.findAppointment(
            [...vm.upcomingReservations, ...vm.pastReservations],
            widget.appointment.id,
          ) ??
          widget.appointment;
    } catch (_) {
      return widget.appointment;
    }
  }

  void _startCountdownTimer(Appointment appointment) {
    _countdownTimer?.cancel();
    final reservation = appointment.toLegacyReservation();
    final intervalSeconds = UserReservationUiHelpers.countdownRefreshInterval(
      appointment,
      reservation,
    ).inSeconds;
    _countdownTimer = Timer.periodic(
      Duration(seconds: intervalSeconds),
      (_) {
        if (!mounted) return;
        final current = _resolveAppointment(context);
        _updateCountdownState(current);
        final nextSeconds = UserReservationUiHelpers.countdownRefreshInterval(
          current,
          current.toLegacyReservation(),
        ).inSeconds;
        if (nextSeconds != intervalSeconds) {
          _startCountdownTimer(current);
        }
      },
    );
  }

  void _updateCountdownState(Appointment appointment) {
    final reservation = appointment.toLegacyReservation();
    final showChip = UserReservationUiHelpers.shouldShowCountdownChip(
      appointment,
      reservation,
    );
    setState(() {
      _timeLeftLabel =
          showChip
              ? UserReservationUiHelpers.timeUntilLabel(
                appointment,
                reservation,
              )
              : '';
      _canJoin = UserReservationUiHelpers.canUserJoin(
        appointment,
        reservation,
      );
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _openCounselorProfile(
    BuildContext context,
    Appointment appointment,
  ) async {
    final serviceProvider = context.read<ServiceProvider>();
    final userVm = context.read<UserViewModel>();
    final categoryId = UserReservationUiHelpers.categoryIdForAppointment(
      appointment,
      userVm,
    );

    final resolved = await serviceProvider.resolveCounselorById(
      appointment.counselor.id,
      categoryId: categoryId,
      showGlobalLoading: true,
    );
    final counselor =
        resolved ??
        UserReservationUiHelpers.counselorDataFromAppointment(appointment);

    if (!context.mounted) return;

    final sectionId = UserReservationUiHelpers.sectionIdForCounselorDetail(
      appointment,
      userVm,
      counselor,
    );

    await Get.to(
      () => CounselorDetailScreen(
        model: counselor,
        sectionId: sectionId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<BookingViewmodel>(
      builder: (context, vm, _) {
        final appointment =
            UserReservationUiHelpers.findAppointment(
              [...vm.upcomingReservations, ...vm.pastReservations],
              widget.appointment.id,
            ) ??
            widget.appointment;
        final reservation = appointment.toLegacyReservation();
        final isUpcoming =
            UserReservationUiHelpers.isSessionStillUpcoming(appointment);

        return Scaffold(
          backgroundColor: CounselorBookingDesignTokens.pageBackground,
          
          body: Column(
            children: [
              _UserDetailsHeader(
                counselorName: UserReservationUiHelpers.counselorDisplayName(
                  appointment,
                ),
                avatarUrl: UserReservationUiHelpers.counselorAvatarUrl(
                  appointment,
                ),
                badgeLabel: UserReservationUiHelpers.headerBadgeLabel(
                  appointment,
                  isUpcoming,
                ),
                badgeIsConfirmed:
                    UserReservationUiHelpers.headerBadgeIsConfirmed(
                      appointment,
                      isUpcoming,
                    ),
                badgeIsDeclined:
                    UserReservationUiHelpers.headerBadgeIsInactive(
                      appointment,
                    ),
                onClose: () => Get.back(),
                onCounselorDetailsTap:
                    () => _openCounselorProfile(context, appointment),
              ),
            
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    CounselorBookingDesignTokens.confirmedHorizontalPadding.w,
                    24.h,
                    CounselorBookingDesignTokens.confirmedHorizontalPadding.w,
                    160.h,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SectionBlock(
                        icon: Icons.calendar_today_outlined,
                        title: 'Date & Time'.tr,
                        children: [
                          _KeyValueRow(
                            label: 'Date'.tr,
                            value: UserReservationUiHelpers.formatDate(
                              appointment,
                              reservation,
                            ),
                          ),
                          SizedBox(height: 12.h),
                          _KeyValueRow(
                            label: 'Time'.tr,
                            value: UserReservationUiHelpers.formatTimeRange(
                              appointment,
                              reservation,
                            ),
                          ),
                          SizedBox(height: 12.h),
                          _KeyValueRow(
                            label: 'Estimated time'.tr,
                            value: UserReservationUiHelpers.formatEstimatedTime(
                              appointment,
                              reservation,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 32.h),
                      _SectionBlock(
                        icon: Icons.phone_outlined,
                        title: 'Consultation Details'.tr,
                        children: [
                          _KeyValueRow(
                            label: 'Method'.tr,
                            value: appointment.methodText.tr,
                          ),
                          SizedBox(height: 12.h),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: CustomText(
                              text: 'Content'.tr,
                              fontSize: FontConstants.font_14,
                              color: CounselorBookingDesignTokens.labelGrey,
                            ),
                          ),
                          SizedBox(height: 8.h),
                          CustomText(
                            text:
                                appointment.consultationContent != null &&
                                        appointment
                                            .consultationContent!
                                            .trim()
                                            .isNotEmpty
                                    ? appointment.consultationContent!
                                    : '—',
                            fontSize: FontConstants.font_14,
                            color:
                                CounselorBookingDesignTokens.sectionTitleDark,
                            align: TextAlign.start,
                          ),
                        ],
                      ),
                      SizedBox(height: 32.h),
                      _SectionBlock(
                        icon: Icons.info_outline,
                        title: 'Additional Information'.tr,
                        children: [
                          _KeyValueRow(
                            label: 'Status'.tr,
                            value: UserReservationUiHelpers.userStatusLabel(
                              appointment,
                            ),
                            valueColor:
                                UserReservationUiHelpers.isCanceledOrDeclined(
                                      appointment,
                                    )
                                    ? Colors.red
                                    : appointment.isPending
                                    ? CounselorBookingDesignTokens
                                        .pendingBannerText
                                    : appointment.isCompleted
                                    ? CounselorBookingDesignTokens.labelGrey
                                    : (appointment.isConfirmed ||
                                            appointment.isAccepted)
                                        ? CounselorBookingDesignTokens
                                            .confirmedStatusGreen
                                        : null,
                          ),
                          SizedBox(height: 12.h),
                          _KeyValueRow(
                            label: 'Consultation Type'.tr,
                            value:
                                UserReservationUiHelpers.consultationTypeLabel(
                                  appointment,
                                ),
                          ),
                          SizedBox(height: 12.h),
                          _KeyValueRow(
                            label: 'Method coin rate (per min)'.tr,
                            value:
                                UserReservationUiHelpers
                                    .formatMethodCoinsPerMinute(
                                  appointment,
                                ),
                          ),
                          SizedBox(height: 12.h),
                          _KeyValueRow(
                            label: 'Expected Coins'.tr,
                            value: UserReservationUiHelpers.formatExpectedCoins(
                              appointment,
                            ),
                          ),
                          if (appointment.isDeclined) ...[
                            SizedBox(height: 12.h),
                            _KeyValueRow(
                              label: 'Rejection Reason'.tr,
                              value: UserReservationUiHelpers.declineMessage(
                                appointment,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              _UserDetailsFooter(
                timeLeftLabel: _timeLeftLabel,
                isUpcoming: isUpcoming,
                showPendingBanner:
                    UserReservationUiHelpers.showPendingFooter(
                      appointment,
                      isUpcoming,
                    ),
                showAcceptedBanner:
                    UserReservationUiHelpers.showAcceptedBanner(
                      appointment,
                      isUpcoming,
                    ),
                acceptedBannerMessage:
                    UserReservationUiHelpers.acceptedBannerMessage(
                      appointment,
                    ),
                showConfirmedBanner:
                    UserReservationUiHelpers.showConfirmedBanner(
                      appointment,
                      isUpcoming,
                    ),
                showCompletedBanner:
                    UserReservationUiHelpers.showCompletedFooter(
                      appointment,
                      isUpcoming,
                    ),
                showDeclinedBanner:
                    UserReservationUiHelpers.showDeclinedFooter(appointment),
                declineMessage: UserReservationUiHelpers.declineMessage(
                  appointment,
                ),
                showCanceledBanner:
                    UserReservationUiHelpers.showCanceledFooter(appointment),
                canceledMessage: UserReservationUiHelpers.canceledMessage(
                  appointment,
                ),
                showJoinNow:
                    UserReservationUiHelpers.shouldShowJoinNowButton(
                      appointment,
                      reservation,
                    ),
                canJoin:
                    _canJoin &&
                    isUpcoming &&
                    !appointment.isDeclined &&
                    !UserReservationUiHelpers.isCanceledOnly(appointment),
                onJoin: () => _handleJoinConsultation(context, appointment),
              ),
          
          SizedBox(height: scrollBottomInset(context)),
            ],
          ),
        );
      },
    );
  }

  Future<void> _refreshBookingsAfterCall() async {
    if (!mounted) return;
    final vm = context.read<BookingViewmodel>();
    await vm.fetchReservations(status: 'upcoming');
    await vm.fetchReservations(status: 'past');
    if (!mounted) return;
    _updateCountdownState(_resolveAppointment(context));
  }

  Future<void> _handleJoinConsultation(
    BuildContext context,
    Appointment appointment,
  ) async {
    final reservation = widget.reservation;

    await UserReservationUiHelpers.notifyCounselorUserIsWaiting(appointment);

    // Prefer API chanel_id; typed fallback avoids wrong consultnow_/appointment_ prefix.
    final channelName = resolveCallChannelName(
      chanelId: appointment.chanelId,
      appointmentId: appointment.id,
      type: appointment.type,
    );
    final userId = AgoraConfig.generateUserId();

    if (reservation.method.contains('Video')) {
      await CallEngineSelector.navigateToVideoCall(
        counselorName: UserReservationUiHelpers.counselorDisplayName(appointment),
        channelName: channelName,
        userId: userId,
        appointmentId: appointment.id,
        counselorId: appointment.counselor.id,
        counselorImage: appointment.counselor.image,
        isCounselor: false,
        isTroat: appointment.isTroat,
      );
    } else if (reservation.method.contains('Phone') ||
        reservation.method.contains('Voice')) {
      await CallEngineSelector.navigateToVoiceCall(
        counselorName: UserReservationUiHelpers.counselorDisplayName(appointment),
        channelName: channelName,
        userId: userId,
        appointmentId: appointment.id,
        counselorId: appointment.counselor.id,
        counselorImage: appointment.counselor.image,
        isCounselor: false,
        isTroat: appointment.isTroat,
      );
    } else if (reservation.method.contains('Chat')) {
      await Get.to(
        () => ChatScreen(
          counselorName: UserReservationUiHelpers.counselorDisplayName(appointment),
          channelName: channelName,
          userId: userId,
          appointmentId: appointment.id,
          counselorId: appointment.counselor.id,
          isCounselor: false,
          isTroat: appointment.isTroat,
        ),
      );
    } else {
      await CallEngineSelector.navigateToVideoCall(
        counselorName: UserReservationUiHelpers.counselorDisplayName(appointment),
        channelName: channelName,
        userId: userId,
        appointmentId: appointment.id,
        counselorId: appointment.counselor.id,
        counselorImage: appointment.counselor.image,
        isCounselor: false,
        isTroat: appointment.isTroat,
      );
    }

    await _refreshBookingsAfterCall();
  }
}

class _UserDetailsHeader extends StatelessWidget {
  final String counselorName;
  final String avatarUrl;
  final String badgeLabel;
  final bool badgeIsConfirmed;
  final bool badgeIsDeclined;
  final VoidCallback onClose;
   final VoidCallback onCounselorDetailsTap;

  const _UserDetailsHeader({
    required this.counselorName,
    required this.avatarUrl,
    required this.badgeLabel,
    required this.badgeIsConfirmed,
    required this.badgeIsDeclined,
    required this.onClose,
    required this.onCounselorDetailsTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 172.h,
      decoration: const BoxDecoration(
        gradient: CounselorBookingDesignTokens.confirmedHeaderGradient,
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(24.w, 8.h, 24.w, 24.h),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CustomText(
                    text: 'Reservation Details'.tr,
                    fontSize: FontConstants.font_18,
                    weight: FontWeightConstants.semiBold,
                    color: Colors.white,
                  ),
                  GestureDetector(
                    onTap: onClose,
                    child: Icon(Icons.close, color: Colors.white, size: 24.w),
                  ),
                ],
              ),
              SizedBox(height: 20.h),
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(2.w),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.3),
                        width: 2,
                      ),
                    ),
                    child: ClipOval(
                      child: GestureDetector(
                        onTap: onCounselorDetailsTap,
                        child: CachedNetworkImage(
                          imageUrl: avatarUrl,
                          width: 44.w,
                          height: 44.w,
                          fit: BoxFit.cover,
                          errorWidget:
                              (_, __, ___) => _AvatarPlaceholder(name: counselorName),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 16.w),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: onCounselorDetailsTap,
                        child: CustomText(
                          text: counselorName,
                          fontSize: FontConstants.font_16,
                          weight: FontWeightConstants.medium,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.w,
                          vertical: 4.h,
                        ),
                        decoration: BoxDecoration(
                          color:
                              badgeIsDeclined
                                  ? Colors.red
                                  : badgeIsConfirmed
                                  ? CounselorBookingDesignTokens
                                      .confirmedBadgeGreen
                                  : CounselorBookingDesignTokens
                                      .scheduledBadgeBackground,
                          borderRadius: BorderRadius.circular(
                            CounselorBookingDesignTokens.radiusPill.r,
                          ),
                        ),
                        child: CustomText(
                          text: badgeLabel,
                          fontSize: FontConstants.font_12,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarPlaceholder extends StatelessWidget {
  final String name;

  const _AvatarPlaceholder({required this.name});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44.w,
      height: 44.w,
      color: Colors.white.withValues(alpha: 0.2),
      alignment: Alignment.center,
      child: CustomText(
        text: name.isNotEmpty ? name[0].toUpperCase() : '?',
        fontSize: FontConstants.font_16,
        weight: FontWeightConstants.bold,
        color: Colors.white,
      ),
    );
  }
}

class _SectionBlock extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;

  const _SectionBlock({
    required this.icon,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              icon,
              size: 24.w,
              color: CounselorBookingDesignTokens.primaryBlue,
            ),
            SizedBox(width: 12.w),
            CustomText(
              text: title,
              fontSize: FontConstants.font_16,
              weight: FontWeightConstants.medium,
              color: CounselorBookingDesignTokens.sectionTitleDark,
            ),
          ],
        ),
        Padding(
          padding: EdgeInsets.only(left: 36.w, top: 16.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        ),
      ],
    );
  }
}

class _KeyValueRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _KeyValueRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomText(
          text: label,
          fontSize: FontConstants.font_14,
          color: CounselorBookingDesignTokens.labelGrey,
        ),
        Flexible(
          child: CustomText(
            text: value,
            fontSize: FontConstants.font_14,
            weight: FontWeightConstants.medium,
            align: TextAlign.end,
            color: valueColor ?? CounselorBookingDesignTokens.sectionTitleDark,
          ),
        ),
      ],
    );
  }
}

class _UserDetailsFooter extends StatelessWidget {
  final String timeLeftLabel;
  final bool isUpcoming;
  final bool showPendingBanner;
  final bool showAcceptedBanner;
  final String acceptedBannerMessage;
  final bool showConfirmedBanner;
  final bool showCompletedBanner;
  final bool showDeclinedBanner;
  final String declineMessage;
  final bool showCanceledBanner;
  final String canceledMessage;
  final bool showJoinNow;
  final bool canJoin;
  final VoidCallback onJoin;

  const _UserDetailsFooter({
    required this.timeLeftLabel,
    required this.isUpcoming,
    required this.showPendingBanner,
    required this.showAcceptedBanner,
    required this.acceptedBannerMessage,
    required this.showConfirmedBanner,
    required this.showCompletedBanner,
    required this.showDeclinedBanner,
    required this.declineMessage,
    required this.showCanceledBanner,
    required this.canceledMessage,
    required this.showJoinNow,
    required this.canJoin,
    required this.onJoin,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(24.w, 0, 24.w, 24.h),
      color: CounselorBookingDesignTokens.pageBackground,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (timeLeftLabel.isNotEmpty) ...[
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: CounselorBookingDesignTokens.countdownBackground,
                borderRadius: BorderRadius.circular(
                  CounselorBookingDesignTokens.radiusPill.r,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    showCompletedBanner ? Icons.check_circle_outline : Icons.access_time,
                    size: 16.w,
                    color: CounselorBookingDesignTokens.labelGrey,
                  ),
                  SizedBox(width: 8.w),
                  Flexible(
                    child: CustomText(
                      text: timeLeftLabel,
                      fontSize: FontConstants.font_14,
                      weight: FontWeightConstants.medium,
                      color: CounselorBookingDesignTokens.labelGrey,
                      align: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 12.h),
          ],
          if (showDeclinedBanner)
            _StatusNoticeBanner(
              title: 'Declined'.tr,
              message: declineMessage,
            )
          else if (showCanceledBanner)
            _StatusNoticeBanner(
              title: 'Cancel'.tr,
              message: canceledMessage,
            )
          else if (showPendingBanner)
            _PendingBanner()
          else if (showCompletedBanner)
            _CompletedStatusBanner()
          else ...[
            if (showAcceptedBanner) ...[
              _AcceptedStatusBanner(message: acceptedBannerMessage),
              if (showJoinNow) SizedBox(height: 12.h),
            ] else if (showConfirmedBanner) ...[
              _ConfirmedStatusBanner(),
              if (showJoinNow) SizedBox(height: 12.h),
            ],
            if (showJoinNow)
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: CustomButton(
                  canJoin ? onJoin : null,
                  text: 'Join Now'.tr,
                  color: canJoin ? primaryColor : inactiveColor,
                  textcolor: canJoin ? Colors.white : Colors.grey[500],
                ),
              ),
          ],
        ],
      ),
    );
  }

}

class _StatusNoticeBanner extends StatelessWidget {
  final String title;
  final String message;

  const _StatusNoticeBanner({
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: context.themed(
          CounselorBookingDesignTokens.rejectIconBackground,
          CounselorBookingDesignTokens.rejectRed.withValues(alpha: 0.15),
        ),
        border: Border.all(color: CounselorBookingDesignTokens.rejectRed),
        borderRadius: BorderRadius.circular(
          CounselorBookingDesignTokens.radiusButton.r,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CustomText(
            text: title,
            fontSize: FontConstants.font_14,
            weight: FontWeightConstants.medium,
            color: CounselorBookingDesignTokens.rejectRed,
          ),
          SizedBox(height: 8.h),
          CustomText(
            text: message,
            fontSize: FontConstants.font_14,
            color: CounselorBookingDesignTokens.contentBodyGrey,
            align: TextAlign.start,
          ),
        ],
      ),
    );
  }
}

class _PendingBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: context.themed(
          CounselorBookingDesignTokens.pendingBannerBackground,
          CounselorBookingDesignTokens.pendingOrange.withValues(alpha: 0.15),
        ),
        border: Border.all(
          color: context.themed(
            CounselorBookingDesignTokens.pendingBannerBorder,
            CounselorBookingDesignTokens.pendingOrange.withValues(alpha: 0.4),
          ),
        ),
        borderRadius: BorderRadius.circular(
          CounselorBookingDesignTokens.radiusButton.r,
        ),
      ),
      child: CustomText(
        text: 'Reservation not yet confirmed.'.tr,
        fontSize: FontConstants.font_14,
        weight: FontWeightConstants.medium,
        color: CounselorBookingDesignTokens.pendingBannerText,
        align: TextAlign.center,
      ),
    );
  }
}

class _AcceptedStatusBanner extends StatelessWidget {
  final String message;

  const _AcceptedStatusBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: context.themed(
          CounselorBookingDesignTokens.pendingBannerBackground,
          CounselorBookingDesignTokens.pendingOrange.withValues(alpha: 0.15),
        ),
        border: Border.all(
          color: context.themed(
            CounselorBookingDesignTokens.pendingBannerBorder,
            CounselorBookingDesignTokens.pendingOrange.withValues(alpha: 0.4),
          ),
        ),
        borderRadius: BorderRadius.circular(
          CounselorBookingDesignTokens.radiusButton.r,
        ),
      ),
      child: Column(
        children: [
          CustomText(
            text: 'Reservation Accepted'.tr,
            fontSize: FontConstants.font_14,
            weight: FontWeightConstants.medium,
            color: CounselorBookingDesignTokens.pendingBannerText,
            align: TextAlign.center,
          ),
          SizedBox(height: 8.h),
          CustomText(
            text: message,
            fontSize: FontConstants.font_13,
            color: CounselorBookingDesignTokens.contentBodyGrey,
            align: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ConfirmedStatusBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 38.h,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.themed(
          CounselorBookingDesignTokens.confirmedButtonBackground,
          CounselorBookingDesignTokens.confirmedStatusGreen.withValues(
            alpha: 0.15,
          ),
        ),
        border: Border.all(
          color: context.themed(
            CounselorBookingDesignTokens.confirmedButtonBorder,
            CounselorBookingDesignTokens.confirmedStatusGreen.withValues(
              alpha: 0.4,
            ),
          ),
        ),
        borderRadius: BorderRadius.circular(
          CounselorBookingDesignTokens.radiusButton.r,
        ),
      ),
      child: CustomText(
        text: 'Reservation Confirmed'.tr,
        fontSize: FontConstants.font_14,
        weight: FontWeightConstants.medium,
        color: context.themed(
          CounselorBookingDesignTokens.confirmedButtonGreen,
          CounselorBookingDesignTokens.confirmedBadgeGreen,
        ),
      ),
    );
  }
}

class _CompletedStatusBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 38.h,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: CounselorBookingDesignTokens.countdownBackground,
        border: Border.all(color: CounselorBookingDesignTokens.dividerGrey),
        borderRadius: BorderRadius.circular(
          CounselorBookingDesignTokens.radiusButton.r,
        ),
      ),
      child: CustomText(
        text: 'Completed'.tr,
        fontSize: FontConstants.font_14,
        weight: FontWeightConstants.medium,
        color: CounselorBookingDesignTokens.labelGrey,
      ),
    );
  }
}
