import 'package:cached_network_image/cached_network_image.dart';
import 'package:deepinheart/Controller/Viewmodel/counselor_appointment_provider.dart';
import 'package:deepinheart/screens/home/detail_screens/tarot_reading_screen.dart';
import 'package:deepinheart/screens_consoler/models/appointment_model.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_accept_booking_dialog.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_appointment_ui_helpers.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_booking_design_tokens.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_reject_booking_dialog.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

class CounselorPendingBookingScreen extends StatelessWidget {
  final AppointmentData appointment;

  const CounselorPendingBookingScreen({super.key, required this.appointment});

  @override
  Widget build(BuildContext context) {
    return Consumer<CounselorAppointmentProvider>(
      builder: (context, provider, _) {
        final current = provider.appointments.firstWhere(
          (a) => a.id == appointment.id,
          orElse: () => appointment,
        );

        return _CounselorPendingBookingBody(appointment: current);
      },
    );
  }
}

class _CounselorPendingBookingBody extends StatefulWidget {
  final AppointmentData appointment;

  const _CounselorPendingBookingBody({required this.appointment});

  @override
  State<_CounselorPendingBookingBody> createState() =>
      _CounselorPendingBookingBodyState();
}

class _CounselorPendingBookingBodyState extends State<_CounselorPendingBookingBody> {
  late final TextEditingController _durationController;
  late int _estimatedDurationMinutes;
  late int _estimatedCoins;

  AppointmentData get appointment => widget.appointment;

  @override
  void initState() {
    super.initState();
    _estimatedDurationMinutes =
        CounselorAppointmentUiHelpers.durationMinutes(appointment) ?? 30;
    _durationController = TextEditingController(
      text: '$_estimatedDurationMinutes',
    );
    _estimatedCoins = CounselorAppointmentUiHelpers.estimatedReservedCoins(
      appointment,
      _estimatedDurationMinutes,
    );

    if (appointment.isConsultNow) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final current = appointment;
        Get.back();
        CounselorAppointmentUiHelpers.handleConsultNowBodyTap(
          context,
          current,
          showAcceptDialog: () {
            showCounselorAcceptBookingDialog(
              context: context,
              appointment: current,
              onAccepted: () {},
              estimatedDurationMinutes: _estimatedDurationMinutes,
            );
          },
        );
      });
    }
  }

  @override
  void dispose() {
    _durationController.dispose();
    super.dispose();
  }

  void _onDurationChanged(String value) {
    final parsed = int.tryParse(value);
    if (parsed == null || parsed <= 0) return;

    setState(() {
      _estimatedDurationMinutes = parsed;
      _estimatedCoins = CounselorAppointmentUiHelpers.estimatedReservedCoins(
        appointment,
        parsed,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final clientName = (appointment.user?.displayName.isNotEmpty == true ? appointment.user!.displayName : 'Client'.tr);
    final clientImage = appointment.user?.image;
    final category =
        CounselorAppointmentUiHelpers.categorySubtitle(appointment) ??
        'Consultation'.tr;
    return Scaffold(
      backgroundColor: CounselorBookingDesignTokens.pageBackground,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _PendingHeader(onClose: () => Get.back()),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  CounselorBookingDesignTokens.pendingHorizontalPadding.w,
                  20.h,
                  CounselorBookingDesignTokens.pendingHorizontalPadding.w,
                  16.h,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ClientCard(
                      name: clientName,
                      imageUrl: clientImage,
                      category: category,
                    ),
                    SizedBox(height: 16.h),
                    _DetailsCard(
                      appointment: appointment,
                      durationController: _durationController,
                      estimatedCoins: _estimatedCoins,
                      onDurationChanged: _onDurationChanged,
                    ),
                    _ConsultationContentBox(
                      content: appointment.counsultaionContent,
                    ),
                  ],
                ),
              ),
            ),
            _BottomActions(
              onReject:
                  () => showCounselorRejectBookingDialog(
                    context: context,
                    appointment: appointment,
                    onRejected: () {
                      Get.back();
                    },
                  ),
              onAccept:
                  () => showCounselorAcceptBookingDialog(
                    context: context,
                    appointment: appointment,
                    onAccepted: () => Get.back(),
                    estimatedDurationMinutes: _estimatedDurationMinutes,
                  ),
            ),
           SizedBox(height: scrollBottomInset(context)),
          ],
        ),
      ),
    );
  }
}

class _PendingHeader extends StatelessWidget {
  final VoidCallback onClose;

  const _PendingHeader({required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 60.h,
      color: CounselorBookingDesignTokens.primaryBlue,
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      child: Row(
        children: [
          Icon(Icons.event_note, color: Colors.white, size: 24.w),
          SizedBox(width: 12.w),
          Expanded(
            child: CustomText(
              text: 'Booking Details'.tr,
              fontSize: FontConstants.font_18,
              weight: FontWeightConstants.medium,
              color: Colors.white,
            ),
          ),
          GestureDetector(
            onTap: onClose,
            child: Icon(Icons.close, color: Colors.white, size: 24.w),
          ),
        ],
      ),
    );
  }
}

class _ClientCard extends StatelessWidget {
  final String name;
  final String? imageUrl;
  final String category;

  const _ClientCard({
    required this.name,
    required this.imageUrl,
    required this.category,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(17.w),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(
          CounselorBookingDesignTokens.radiusCard.r,
        ),
        border: Border.all(color: CounselorBookingDesignTokens.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 1,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipOval(
            child:
                imageUrl != null && imageUrl!.isNotEmpty
                    ? CachedNetworkImage(
                      imageUrl: imageUrl!,
                      width: 48.w,
                      height: 48.w,
                      fit: BoxFit.cover,
                      errorWidget:
                          (_, __, ___) => _AvatarPlaceholder(name: name),
                    )
                    : _AvatarPlaceholder(name: name),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomText(
                  text: name,
                  fontSize: FontConstants.font_16,
                  weight: FontWeightConstants.medium,
                  color: CounselorBookingDesignTokens.titleDark,
                ),
                SizedBox(height: 4.h),
                CustomText(
                  text: category,
                  fontSize: FontConstants.font_14,
                  color: CounselorBookingDesignTokens.labelGrey,
                ),
              ],
            ),
          ),
        ],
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
      width: 48.w,
      height: 48.w,
      color: CounselorBookingDesignTokens.primaryBlue.withValues(alpha: 0.15),
      alignment: Alignment.center,
      child: CustomText(
        text: name.isNotEmpty ? name[0].toUpperCase() : '?',
        fontSize: FontConstants.font_18,
        weight: FontWeightConstants.bold,
        color: CounselorBookingDesignTokens.primaryBlue,
      ),
    );
  }
}

class _DetailsCard extends StatelessWidget {
  final AppointmentData appointment;
  final TextEditingController durationController;
  final int estimatedCoins;
  final ValueChanged<String> onDurationChanged;

  const _DetailsCard({
    required this.appointment,
    required this.durationController,
    required this.estimatedCoins,
    required this.onDurationChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(
          CounselorBookingDesignTokens.radiusCard.r,
        ),
        border: Border.all(color: CounselorBookingDesignTokens.cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 1,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Column(
        children: [
          _DetailRow(
            icon: Icons.calendar_today_outlined,
            label: 'Date & Time'.tr,
            value: CounselorAppointmentUiHelpers.formatBookingDateTime(
              appointment,
            ),
          ),
          _rowDivider(),
          _DetailRow(
            icon: Icons.phone_outlined,
            label: 'Consultation Method'.tr,
            value: appointment.methodText.tr,
          ),
          _rowDivider(),
          _DetailRow(
            icon: Icons.info_outline,
            label: 'Status'.tr,
            value: 'Pending'.tr,
            valueColor: CounselorBookingDesignTokens.pendingOrange,
          ),
          _rowDivider(),
          _DetailRow(
            icon: Icons.person_outline,
            label: 'Type'.tr,
            value: CounselorAppointmentUiHelpers.consultationTypeLabel(
              appointment,
            ),
          ),
          _rowDivider(),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.access_time,
                  size: 24.w,
                  color: CounselorBookingDesignTokens.labelGrey,
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CustomText(
                        text: 'Expected Duration'.tr,
                        fontSize: FontConstants.font_14,
                        color: CounselorBookingDesignTokens.labelGrey,
                      ),
                      SizedBox(height: 4.h),
                      Row(
                        children: [
                          SizedBox(
                            width: 80.w,
                            height: 30.h,
                            child: TextField(
                              controller: durationController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: FontConstants.font_14,
                                color: CounselorBookingDesignTokens.titleDark,
                              ),
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 9.w,
                                  vertical: 5.h,
                                ),
                                filled: true,
                                fillColor: context.themed(
                                  Colors.white,
                                  darkSurfaceAltColor,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    CounselorBookingDesignTokens.radiusButton.r,
                                  ),
                                  borderSide: BorderSide(
                                    color:
                                        CounselorBookingDesignTokens.inputBorder,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    CounselorBookingDesignTokens.radiusButton.r,
                                  ),
                                  borderSide: BorderSide(
                                    color:
                                        CounselorBookingDesignTokens.inputBorder,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(
                                    CounselorBookingDesignTokens.radiusButton.r,
                                  ),
                                  borderSide: const BorderSide(
                                    color: CounselorBookingDesignTokens.primaryBlue,
                                  ),
                                ),
                              ),
                              onChanged: onDurationChanged,
                            ),
                          ),
                          SizedBox(width: 8.w),
                          CustomText(
                            text: 'minutes'.tr,
                            fontSize: FontConstants.font_14,
                            color: CounselorBookingDesignTokens.labelGrey,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 16.w),
                Icon(
                  Icons.monetization_on_outlined,
                  size: 24.w,
                  color: CounselorBookingDesignTokens.labelGrey,
                ),
                SizedBox(width: 8.w),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomText(
                      text: 'Coins'.tr,
                      fontSize: FontConstants.font_14,
                      color: CounselorBookingDesignTokens.labelGrey,
                    ),
                    SizedBox(height: 4.h),
                    CustomText(
                      text: CounselorAppointmentUiHelpers.formatCoins(
                        estimatedCoins,
                      ),
                      fontSize: FontConstants.font_16,
                      weight: FontWeightConstants.medium,
                      color: CounselorBookingDesignTokens.titleDark,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rowDivider() {
    return Divider(
      height: 1,
      thickness: 1,
      color: CounselorBookingDesignTokens.cardBorder,
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 24.w, color: CounselorBookingDesignTokens.labelGrey),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomText(
                  text: label,
                  fontSize: FontConstants.font_14,
                  color: CounselorBookingDesignTokens.labelGrey,
                ),
                SizedBox(height: 4.h),
                CustomText(
                  text: value,
                  fontSize: FontConstants.font_16,
                  weight: FontWeightConstants.medium,
                  color:
                      valueColor ?? CounselorBookingDesignTokens.titleDark,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConsultationContentBox extends StatelessWidget {
  final String? content;

  const _ConsultationContentBox({required this.content});

  static const double _bodyLineHeight = 22.75 / 14;

  @override
  Widget build(BuildContext context) {
    final bodyText =
        content != null && content!.trim().isNotEmpty ? content!.trim() : '—';

    return Padding(
      padding: EdgeInsets.only(top: 16.h, bottom: 24.h),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: CounselorBookingDesignTokens.contentBoxBackground,
          borderRadius: BorderRadius.circular(
            CounselorBookingDesignTokens.radiusCard.r,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: 8.h),
              child: SizedBox(
                height: 22.h,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(top: 2.h, right: 8.w),
                      child: Icon(
                        Icons.description_outlined,
                        size: 20.w,
                        color: CounselorBookingDesignTokens.primaryBlue,
                      ),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: CustomText(
                          text: 'Consultation Content'.tr,
                          fontSize: FontConstants.font_14,
                          weight: FontWeightConstants.medium,
                          height: 20 / 14,
                          color: CounselorBookingDesignTokens.primaryBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(left: 28.w),
              child: CustomText(
                text: bodyText,
                fontSize: FontConstants.font_14,
                height: _bodyLineHeight,
                color: CounselorBookingDesignTokens.contentBodyGrey,
                align: TextAlign.start,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomActions extends StatelessWidget {
  final VoidCallback onReject;
  final VoidCallback onAccept;

  const _BottomActions({required this.onReject, required this.onAccept});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(16.w, 17.h, 16.w, 16.h),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        border: Border(top: BorderSide(color: CounselorBookingDesignTokens.dividerGrey)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 47.h,
                child: OutlinedButton(
                  onPressed: onReject,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(
                      color: CounselorBookingDesignTokens.rejectRed,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        CounselorBookingDesignTokens.radiusButton.r,
                      ),
                    ),
                  ),
                  child: CustomText(
                    text: 'Reject'.tr,
                    fontSize: FontConstants.font_14,
                    weight: FontWeightConstants.medium,
                    color: CounselorBookingDesignTokens.rejectRed,
                  ),
                ),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: SizedBox(
                height: 47.h,
                child: ElevatedButton(
                  onPressed: onAccept,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CounselorBookingDesignTokens.primaryBlue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        CounselorBookingDesignTokens.radiusButton.r,
                      ),
                    ),
                    elevation: 0,
                  ),
                  child: CustomText(
                    text: 'Accept'.tr,
                    fontSize: FontConstants.font_14,
                    weight: FontWeightConstants.medium,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
