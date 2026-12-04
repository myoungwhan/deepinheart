import 'package:deepinheart/Controller/Viewmodel/counselor_appointment_provider.dart';
import 'package:deepinheart/screens_consoler/models/appointment_model.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_appointment_ui_helpers.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_booking_design_tokens.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

Future<void> showCounselorAcceptBookingDialog({
  required BuildContext context,
  required AppointmentData appointment,
  required VoidCallback onAccepted,
  int? estimatedDurationMinutes,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return CounselorAcceptBookingDialog(
        hostContext: context,
        appointment: appointment,
        onAccepted: onAccepted,
        estimatedDurationMinutes: estimatedDurationMinutes,
      );
    },
  );
}

class CounselorAcceptBookingDialog extends StatefulWidget {
  final BuildContext hostContext;
  final AppointmentData appointment;
  final VoidCallback onAccepted;
  final int? estimatedDurationMinutes;

  const CounselorAcceptBookingDialog({
    super.key,
    required this.hostContext,
    required this.appointment,
    required this.onAccepted,
    this.estimatedDurationMinutes,
  });

  @override
  State<CounselorAcceptBookingDialog> createState() =>
      _CounselorAcceptBookingDialogState();
}

class _CounselorAcceptBookingDialogState
    extends State<CounselorAcceptBookingDialog> {
  bool _isLoading = false;

  Future<void> _onConfirm() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    final durationMinutes =
        widget.estimatedDurationMinutes ??
        (widget.appointment.isAppointment ? 30 : null);

    final success = await widget.hostContext
        .read<CounselorAppointmentProvider>()
        .acceptAppointment(
          context: widget.hostContext,
          appointmentId: widget.appointment.id,
          estimatedDurationMinutes: durationMinutes,
        );

    if (!mounted) return;

    if (success) {
      Navigator.of(context).pop();
      widget.onAccepted();

      if (widget.appointment.type.toLowerCase() == 'consult_now') {
        await CounselorAppointmentUiHelpers.startConsultNowSession(
          widget.hostContext,
          widget.appointment.copyWith(
            counselorStatus: 'accept',
            status: 'upcoming',
          ),
        );
      }
    } else {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
      child: Container(
        width: 343.w,
        padding: EdgeInsets.all(24.w),
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(
            CounselorBookingDesignTokens.radiusCard.r,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomText(
              text: (widget.appointment.isConsultNow
                      ? 'Do you want to accept this request?'
                      : 'Do you want to accept this booking?')
                  .tr,
              fontSize: FontConstants.font_14,
              align: TextAlign.center,
              color: CounselorBookingDesignTokens.titleDark,
            ),
            SizedBox(height: 24.h),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 39.h,
                    child: OutlinedButton(
                      onPressed: _isLoading ? null : () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: CounselorBookingDesignTokens.inputBorder,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            CounselorBookingDesignTokens.radiusButton.r,
                          ),
                        ),
                      ),
                      child: CustomText(
                        text: 'Cancel'.tr,
                        fontSize: FontConstants.font_14,
                        color: CounselorBookingDesignTokens.contentBodyGrey,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: SizedBox(
                    height: 39.h,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _onConfirm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: CounselorBookingDesignTokens.primaryBlue,
                        disabledBackgroundColor:
                            CounselorBookingDesignTokens.primaryBlue
                                .withValues(alpha: 0.6),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            CounselorBookingDesignTokens.radiusButton.r,
                          ),
                        ),
                        elevation: 0,
                      ),
                      child:
                          _isLoading
                              ? SizedBox(
                                width: 18.w,
                                height: 18.w,
                                child: const CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                              : CustomText(
                                text: 'Confirm'.tr,
                                fontSize: FontConstants.font_14,
                                color: Colors.white,
                              ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
