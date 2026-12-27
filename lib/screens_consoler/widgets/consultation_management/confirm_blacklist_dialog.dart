import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_booking_design_tokens.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// Returns true when user confirms blacklist / unblacklist.
Future<bool?> showConfirmBlacklistDialog({
  required BuildContext context,
  bool isUnblacklist = false,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) => ConfirmBlacklistDialog(
      isUnblacklist: isUnblacklist,
    ),
  );
}

class ConfirmBlacklistDialog extends StatefulWidget {
  final bool isUnblacklist;

  const ConfirmBlacklistDialog({
    super.key,
    this.isUnblacklist = false,
  });

  @override
  State<ConfirmBlacklistDialog> createState() => _ConfirmBlacklistDialogState();
}

class _ConfirmBlacklistDialogState extends State<ConfirmBlacklistDialog> {
  bool _isLoading = false;

  bool get _isKorean => Get.locale?.languageCode == 'ko';

  Future<void> _onConfirm() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 16.w),
      child: Container(
        width: 340.w,
        decoration: BoxDecoration(
          color: context.surfaceColor,
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: _isKorean ? _buildKoreanLayout() : _buildEnglishLayout(),
      ),
    );
  }

  Widget _buildEnglishLayout() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: EdgeInsets.fromLTRB(24.w, 16.h, 24.w, 17.h),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: CounselorBookingDesignTokens.dividerGrey),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              CustomText(
                text: widget.isUnblacklist
                    ? 'Confirm Unblacklist'.tr
                    : 'Confirm Blacklist'.tr,
                fontSize: FontConstants.font_18,
                weight: FontWeightConstants.semiBold,
                color: CounselorBookingDesignTokens.titleDark,
              ),
              GestureDetector(
                onTap: () => Navigator.of(context).pop(false),
                child: Icon(
                  Icons.close,
                  size: 20.sp,
                  color: CounselorBookingDesignTokens.labelGrey,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            children: [
              _warningIcon(),
              SizedBox(height: 16.h),
              CustomText(
                text: widget.isUnblacklist
                    ? 'Are you sure you want to unblacklist this client?'.tr
                    : 'Are you sure you want to blacklist this client?'.tr,
                fontSize: FontConstants.font_14,
                color: context.themed(const Color(0xFF374151), Colors.white),
                align: TextAlign.center,
              ),
              SizedBox(height: 8.h),
              CustomText(
                text: widget.isUnblacklist
                    ? 'They will be able to book sessions with you again.'.tr
                    : 'This action will prevent them from booking future sessions with you.'
                        .tr,
                fontSize: FontConstants.font_12,
                color: CounselorBookingDesignTokens.placeholderGrey,
                align: TextAlign.center,
              ),
              SizedBox(height: 24.h),
              _actionButtons(
                confirmLabel: widget.isUnblacklist
                    ? 'Confirm Unblacklist'.tr
                    : 'Confirm Blacklist'.tr,
                confirmColor: widget.isUnblacklist
                    ? const Color(0xFF3B82F6)
                    : const Color(0xFFDC2626),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildKoreanLayout() {
    return Padding(
      padding: EdgeInsets.all(24.w),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _warningIcon(),
          SizedBox(height: 12.h),
          CustomText(
            text: widget.isUnblacklist
                ? 'Are you sure you want to unblacklist this client?'.tr
                : 'Are you sure you want to blacklist this client?'.tr,
            fontSize: FontConstants.font_18,
            weight: FontWeightConstants.semiBold,
            color: CounselorBookingDesignTokens.titleDark,
            align: TextAlign.center,
          ),
          SizedBox(height: 8.h),
          CustomText(
            text: widget.isUnblacklist
                ? 'They will be able to book sessions with you again.'.tr
                : 'This action will prevent them from booking future sessions with you.'
                    .tr,
            fontSize: FontConstants.font_14,
            color: CounselorBookingDesignTokens.placeholderGrey,
            align: TextAlign.center,
          ),
          SizedBox(height: 24.h),
          _actionButtons(
            confirmLabel: 'Confirm'.tr,
            confirmColor: widget.isUnblacklist
                ? const Color(0xFF3B82F6)
                : const Color(0xFFEF4444),
          ),
        ],
      ),
    );
  }

  Widget _warningIcon() {
    final isUnblacklist = widget.isUnblacklist;
    return Container(
      width: 48.w,
      height: 48.w,
      decoration: BoxDecoration(
        color: isUnblacklist
            ? const Color(0xFFDBEAFE)
            : CounselorBookingDesignTokens.rejectIconBackground,
        shape: BoxShape.circle,
      ),
      child: Icon(
        isUnblacklist ? Icons.info_outline : Icons.error_outline,
        color: isUnblacklist
            ? const Color(0xFF3B82F6)
            : CounselorBookingDesignTokens.rejectRed,
        size: 24.sp,
      ),
    );
  }

  Widget _actionButtons({
    required String confirmLabel,
    required Color confirmColor,
  }) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 36.h,
            child: OutlinedButton(
              onPressed: _isLoading ? null : () => Navigator.of(context).pop(false),
              style: OutlinedButton.styleFrom(
                backgroundColor: context.surfaceAltColor(
                  const Color(0xFFF3F4F6),
                ),
                side: BorderSide.none,
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 8.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
              child: _singleLineButtonLabel(
                'Cancel'.tr,
                color: context.themed(const Color(0xFF374151), Colors.white),
              ),
            ),
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: SizedBox(
            height: 36.h,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _onConfirm,
              style: ElevatedButton.styleFrom(
                backgroundColor: confirmColor,
                disabledBackgroundColor: confirmColor.withValues(alpha: 0.6),
                elevation: 0,
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 8.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
              child: _isLoading
                  ? SizedBox(
                      width: 18.w,
                      height: 18.w,
                      child: const CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : _singleLineButtonLabel(confirmLabel, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  /// Keeps button labels on one row (Figma `whitespace-nowrap`).
  Widget _singleLineButtonLabel(String text, {required Color color}) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: FontConstants.font_14,
          fontWeight: FontWeightConstants.regular,
          color: color,
          height: 20 / FontConstants.font_14,
        ),
      ),
    );
  }
}
