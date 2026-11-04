import 'package:deepinheart/Controller/Viewmodel/counselor_appointment_provider.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_button.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

Future<void> showCounselorDeleteReservationDialog({
  required BuildContext context,
  required int appointmentId,
  VoidCallback? onDeleted,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => CounselorDeleteReservationDialog(
      appointmentId: appointmentId,
      onDeleted: onDeleted,
    ),
  );
}

class CounselorDeleteReservationDialog extends StatefulWidget {
  final int appointmentId;
  final VoidCallback? onDeleted;

  const CounselorDeleteReservationDialog({
    super.key,
    required this.appointmentId,
    this.onDeleted,
  });

  @override
  State<CounselorDeleteReservationDialog> createState() =>
      _CounselorDeleteReservationDialogState();
}

class _CounselorDeleteReservationDialogState
    extends State<CounselorDeleteReservationDialog> {
  bool _isDeleting = false;

  Future<void> _deleteReservation() async {
    if (_isDeleting) return;

    setState(() => _isDeleting = true);

    final provider = context.read<CounselorAppointmentProvider>();
    final success = await provider.cancelCounselorAppointment(
      context: context,
      appointmentId: widget.appointmentId,
    );

    if (!mounted) return;

    setState(() => _isDeleting = false);

    if (success) {
      Get.back();
      widget.onDeleted?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      insetPadding: EdgeInsets.symmetric(horizontal: 20.w),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15.r)),
      content: SizedBox(
        width: Get.width * 0.8,
        child: Padding(
          padding: EdgeInsets.all(10.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.delete_outline, size: 36.w, color: Colors.red),
              UIHelper.verticalSpaceSm,
              CustomText(
                text: 'Delete Reservation'.tr,
                weight: FontWeightConstants.medium,
                align: TextAlign.center,
                fontSize: FontConstants.font_16,
              ),
              UIHelper.verticalSpaceSm,
              CustomText(
                text:
                    'Are you sure you want to delete this reservation? This action cannot be undone.'
                        .tr,
                fontSize: FontConstants.font_14,
                align: TextAlign.center,
                color: context.textSecondaryColor(Colors.grey[600]!),
                maxlines: 4,
              ),
              UIHelper.verticalSpaceMd,
              CustomButton(
                _isDeleting ? () {} : _deleteReservation,
                text:
                    _isDeleting
                        ? 'Deleting reservation...'.tr
                        : 'Delete'.tr,
                color: Colors.red,
                textcolor: whiteColor,
              ),
              UIHelper.verticalSpaceSm,
              CustomButton(
                _isDeleting ? () {} : () => Get.back(),
                text: 'Cancel'.tr,
                isCancelButton: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
