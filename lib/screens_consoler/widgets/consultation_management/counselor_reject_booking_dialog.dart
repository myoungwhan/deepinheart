import 'package:deepinheart/Controller/Viewmodel/counselor_appointment_provider.dart';
import 'package:deepinheart/screens_consoler/models/appointment_model.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_booking_design_tokens.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

Future<void> showCounselorRejectBookingDialog({
  required BuildContext context,
  required AppointmentData appointment,
  required VoidCallback onRejected,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return CounselorRejectBookingDialog(
        hostContext: context,
        appointment: appointment,
        onRejected: onRejected,
      );
    },
  );
}

class CounselorRejectBookingDialog extends StatefulWidget {
  final BuildContext hostContext;
  final AppointmentData appointment;
  final VoidCallback onRejected;

  const CounselorRejectBookingDialog({
    super.key,
    required this.hostContext,
    required this.appointment,
    required this.onRejected,
  });

  @override
  State<CounselorRejectBookingDialog> createState() =>
      _CounselorRejectBookingDialogState();
}

class _CounselorRejectBookingDialogState
    extends State<CounselorRejectBookingDialog> {
  final TextEditingController _reasonController = TextEditingController();
  bool _isLoading = false;
  String? _errorText;

  static const int _minReasonLength = 10;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _onReject() async {
    final reason = _reasonController.text.trim();
    if (reason.length < _minReasonLength) {
      setState(() {
        _errorText = 'Please provide a detailed reason for rejection'.tr;
      });
      return;
    }

    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _errorText = null;
    });

    final success = await widget.hostContext
        .read<CounselorAppointmentProvider>()
        .declineAppointment(
          context: widget.hostContext,
          appointmentId: widget.appointment.id,
          declineReason: reason,
        );

    if (!mounted) return;

    if (success) {
      Navigator.of(context).pop();
      widget.onRejected();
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
            Container(
              width: 48.w,
              height: 48.w,
              decoration: const BoxDecoration(
                color: CounselorBookingDesignTokens.rejectIconBackground,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.close,
                color: CounselorBookingDesignTokens.rejectRed,
                size: 24.w,
              ),
            ),
            SizedBox(height: 12.h),
            CustomText(
              text: 'Rejection Reason'.tr,
              fontSize: FontConstants.font_18,
              weight: FontWeightConstants.medium,
              align: TextAlign.center,
              color: CounselorBookingDesignTokens.titleDark,
            ),
            SizedBox(height: 8.h),
            CustomText(
              text:
                  'Please provide a reason for rejecting this booking.'.tr,
              fontSize: FontConstants.font_14,
              align: TextAlign.center,
              color: CounselorBookingDesignTokens.labelGrey,
            ),
            SizedBox(height: 16.h),
            TextField(
              controller: _reasonController,
              maxLines: 4,
              onChanged: (_) {
                if (_errorText != null) setState(() => _errorText = null);
              },
              decoration: InputDecoration(
                hintText:
                    'Please provide detailed reason for rejection...'.tr,
                hintStyle: TextStyle(
                  fontSize: FontConstants.font_14.sp,
                  color: CounselorBookingDesignTokens.placeholderGrey,
                ),
                errorText: _errorText,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    CounselorBookingDesignTokens.radiusButton.r,
                  ),
                  borderSide: BorderSide(
                    color: CounselorBookingDesignTokens.inputBorder,
                  ),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    CounselorBookingDesignTokens.radiusButton.r,
                  ),
                  borderSide: BorderSide(
                    color: CounselorBookingDesignTokens.inputBorder,
                  ),
                ),
                contentPadding: EdgeInsets.all(13.w),
              ),
            ),
            SizedBox(height: 16.h),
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
                      onPressed: _isLoading ? null : _onReject,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: CounselorBookingDesignTokens.rejectRed,
                        disabledBackgroundColor:
                            CounselorBookingDesignTokens.rejectRed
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
                                text: 'Reject'.tr,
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
