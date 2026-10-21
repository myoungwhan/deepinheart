import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:deepinheart/Controller/Viewmodel/counselor_appointment_provider.dart';
import 'package:deepinheart/screens/home/detail_screens/tarot_reading_screen.dart';
import 'package:deepinheart/screens_consoler/models/appointment_model.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_delete_reservation_dialog.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_appointment_ui_helpers.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_booking_design_tokens.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_button.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

class CounselorReservationDetailsScreen extends StatefulWidget {
  final AppointmentData appointment;

  const CounselorReservationDetailsScreen({
    super.key,
    required this.appointment,
  });

  @override
  State<CounselorReservationDetailsScreen> createState() =>
      _CounselorReservationDetailsScreenState();
}

class _CounselorReservationDetailsScreenState
    extends State<CounselorReservationDetailsScreen> {
  Timer? _countdownTimer;
  String _timeLeftLabel = '';
  bool _canJoin = false;

  @override
  void initState() {
    super.initState();
    if (widget.appointment.isConsultNow) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final apt = widget.appointment;
        final joinContext = context;
        Get.back();
        final ctx = Get.context ?? joinContext;
        await CounselorAppointmentUiHelpers.startConsultNowSession(ctx, apt);
      });
      return;
    }

    _updateCountdownState(widget.appointment);
    _startCountdownTimer(widget.appointment);
  }

  AppointmentData _resolveAppointment() {
    final provider = context.read<CounselorAppointmentProvider>();
    return provider.appointments.firstWhere(
      (a) => a.id == widget.appointment.id,
      orElse: () => widget.appointment,
    );
  }

  void _startCountdownTimer(AppointmentData appointment) {
    _countdownTimer?.cancel();
    final intervalSeconds =
        CounselorAppointmentUiHelpers.countdownRefreshInterval(
          appointment,
        ).inSeconds;
    _countdownTimer = Timer.periodic(Duration(seconds: intervalSeconds), (_) {
      if (!mounted) return;
      final current = _resolveAppointment();
      _updateCountdownState(current);
      final nextSeconds =
          CounselorAppointmentUiHelpers.countdownRefreshInterval(
            current,
          ).inSeconds;
      if (nextSeconds != intervalSeconds) {
        _startCountdownTimer(current);
      }
    });
  }

  void _updateCountdownState(AppointmentData appointment) {
    if (!mounted) return;
    setState(() {
      _timeLeftLabel =
          CounselorAppointmentUiHelpers.timeUntilReservationLabel(appointment);
      _canJoin = CounselorAppointmentUiHelpers.canCounselorJoin(appointment);
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _handleJoin(AppointmentData appointment) async {
    await CounselorAppointmentUiHelpers.startConsultNowSession(
      context,
      appointment,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<CounselorAppointmentProvider>(
      builder: (context, provider, _) {
        final current = provider.appointments.firstWhere(
          (a) => a.id == widget.appointment.id,
          orElse: () => widget.appointment,
        );

        return _ReservationDetailsBody(
          appointment: current,
          timeLeftLabel: _timeLeftLabel,
          showJoinNow:
              CounselorAppointmentUiHelpers.shouldShowJoinNowButton(current),
          canJoin: _canJoin,
          onJoin: () => _handleJoin(current),
        );
      },
    );
  }
}

class _ReservationDetailsBody extends StatelessWidget {
  final AppointmentData appointment;
  final String timeLeftLabel;
  final bool showJoinNow;
  final bool canJoin;
  final VoidCallback onJoin;

  const _ReservationDetailsBody({
    required this.appointment,
    required this.timeLeftLabel,
    required this.showJoinNow,
    required this.canJoin,
    required this.onJoin,
  });

  @override
  Widget build(BuildContext context) {
    final clientName = (appointment.user?.displayName.isNotEmpty == true ? appointment.user!.displayName : 'Client'.tr);
    final clientImage = appointment.user?.image;
    final content = appointment.counsultaionContent;

    return Scaffold(
      backgroundColor: CounselorBookingDesignTokens.pageBackground,
      body: Column(
        children: [
        
          _ConfirmedHeader(
            appointment: appointment,
            clientName: clientName,
            clientImage: clientImage,
            onClose: () => Get.back(),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                CounselorBookingDesignTokens.confirmedHorizontalPadding.w,
                24.h,
                CounselorBookingDesignTokens.confirmedHorizontalPadding.w,
                140.h,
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
                        value: CounselorAppointmentUiHelpers.formatConfirmedDate(
                          appointment,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      _KeyValueRow(
                        label: 'Time'.tr,
                        value: CounselorAppointmentUiHelpers.formatTimeRange(
                          appointment,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      _KeyValueRow(
                        label: 'Duration'.tr,
                        value: CounselorAppointmentUiHelpers.formatDurationLabel(
                          appointment,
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
                            content != null && content.trim().isNotEmpty
                                ? content
                                : '—',
                        fontSize: FontConstants.font_14,
                        color: CounselorBookingDesignTokens.sectionTitleDark,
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
                        value: 'Confirmed'.tr,
                        valueColor: CounselorBookingDesignTokens.confirmedStatusGreen,
                      ),
                      SizedBox(height: 12.h),
                      _KeyValueRow(
                        label: 'Consultation Type'.tr,
                        value:
                            CounselorAppointmentUiHelpers
                                .confirmedConsultationTypeLabel(appointment),
                      ),
                      SizedBox(height: 12.h),
                      _KeyValueRow(
                        label: 'Expected Coins'.tr,
                        value: CounselorAppointmentUiHelpers.formatCoins(
                          appointment.reservedCoins,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          _ConfirmedFooter(
            timeLeftLabel: timeLeftLabel,
            showJoinNow: showJoinNow,
            canJoin: canJoin,
            onJoin: onJoin,
          ),
          SizedBox(height: scrollBottomInset(context)),
        ],
      ),
    );
  }
}

class _ConfirmedHeader extends StatelessWidget {
  final AppointmentData appointment;
  final String clientName;
  final String? clientImage;
  final VoidCallback onClose;

  const _ConfirmedHeader({
    required this.appointment,
    required this.clientName,
    required this.clientImage,
    required this.onClose,
  });

  bool get _canDelete =>
      appointment.isAppointment &&
      appointment.isAccepted &&
      appointment.status.toLowerCase() == 'upcoming' &&
      !appointment.isInProgress;

  void _onDeleteTap(BuildContext context) {
    showCounselorDeleteReservationDialog(
      context: context,
      appointmentId: appointment.id,
      onDeleted: () => Get.back(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(24.w, 32.h, 24.w, 32.h),
      decoration: const BoxDecoration(
        gradient: CounselorBookingDesignTokens.confirmedHeaderGradient,
      ),
      child: SafeArea(
        bottom: false,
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
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_canDelete)
                      GestureDetector(
                        onTap: () => _onDeleteTap(context),
                        child: Icon(
                          Icons.delete_outline,
                          color: Colors.white,
                          size: 24.w,
                        ),
                      ),
                    if (_canDelete) SizedBox(width: 12.w),
                    GestureDetector(
                      onTap: onClose,
                      child: Icon(Icons.close, color: Colors.white, size: 24.w),
                    ),
                  ],
                ),
              ],
            ),
            SizedBox(height: 24.h),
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
                    child:
                        clientImage != null && clientImage!.isNotEmpty
                            ? CachedNetworkImage(
                              imageUrl: clientImage!,
                              width: 44.w,
                              height: 44.w,
                              fit: BoxFit.cover,
                              errorWidget:
                                  (_, __, ___) =>
                                      _SmallAvatarPlaceholder(name: clientName),
                            )
                            : _SmallAvatarPlaceholder(name: clientName),
                  ),
                ),
                SizedBox(width: 16.w),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomText(
                      text: clientName,
                      fontSize: FontConstants.font_16,
                      weight: FontWeightConstants.medium,
                      color: Colors.white,
                    ),
                    SizedBox(height: 4.h),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 8.w,
                        vertical: 4.h,
                      ),
                      decoration: BoxDecoration(
                        color: CounselorBookingDesignTokens.confirmedBadgeGreen,
                        borderRadius: BorderRadius.circular(
                          CounselorBookingDesignTokens.radiusPill.r,
                        ),
                      ),
                      child: CustomText(
                        text: 'Confirmed'.tr,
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
    );
  }
}

class _SmallAvatarPlaceholder extends StatelessWidget {
  final String name;

  const _SmallAvatarPlaceholder({required this.name});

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

class _ConfirmedFooter extends StatelessWidget {
  final String timeLeftLabel;
  final bool showJoinNow;
  final bool canJoin;
  final VoidCallback onJoin;

  const _ConfirmedFooter({
    required this.timeLeftLabel,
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
                    Icons.access_time,
                    size: 16.w,
                    color: CounselorBookingDesignTokens.labelGrey,
                  ),
                  SizedBox(width: 8.w),
                  CustomText(
                    text: timeLeftLabel,
                    fontSize: FontConstants.font_14,
                    weight: FontWeightConstants.medium,
                    color: CounselorBookingDesignTokens.labelGrey,
                  ),
                ],
              ),
            ),
            SizedBox(height: 12.h),
          ],
          Container(
            width: 193.w,
            height: 38.h,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: CounselorBookingDesignTokens.confirmedButtonBackground,
              border: Border.all(
                color: CounselorBookingDesignTokens.confirmedButtonBorder,
              ),
              borderRadius: BorderRadius.circular(
                CounselorBookingDesignTokens.radiusButton.r,
              ),
            ),
            child: CustomText(
              text: 'Reservation Confirmed'.tr,
              fontSize: FontConstants.font_14,
              weight: FontWeightConstants.medium,
              color: CounselorBookingDesignTokens.confirmedButtonGreen,
            ),
          ),
          if (showJoinNow) ...[
            SizedBox(height: 12.h),
            SizedBox(
              width: double.infinity,
              height: 48.h,
              child: CustomButton(
                canJoin ? onJoin : null,
                text: 'Join Now'.tr,
                color: canJoin ? primaryColorConsulor : inactiveColor,
                textcolor: canJoin ? Colors.white : Colors.grey[500],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
