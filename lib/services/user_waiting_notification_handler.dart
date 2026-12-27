import 'package:deepinheart/Controller/Viewmodel/counselor_appointment_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/screens_consoler/models/appointment_model.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_appointment_ui_helpers.dart';
import 'package:deepinheart/services/call_state_manager.dart';
import 'package:deepinheart/services/counselor_waiting_alert_service.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_button.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

/// Forced waiting dialog for the counselor when a user taps Join Now later.
abstract final class UserWaitingNotificationHandler {
  static bool _dialogOpen = false;
  static String? _activeAlertDocId;

  static void handleRemoteMessage(RemoteMessage message) {
    final data = message.data;
    final type = data['type']?.toString();
    final title = (message.notification?.title ?? data['title'] ?? '')
        .toString();
    final isWaiting =
        type == 'user_waiting' ||
        title.contains('User is waiting') ||
        title.contains('상담자 대기') ||
        title.contains('내담자 대기');

    if (!isWaiting) return;

    final name = (data['user_name'] ?? '').toString().trim();
    final appointmentId = int.tryParse(
      (data['appointment_id'] ?? '').toString(),
    );

    showWaitingAlert(
      userName: name,
      appointmentId: appointmentId,
    );
  }

  static void showWaitingAlert({
    required String userName,
    int? appointmentId,
    String? alertDocId,
  }) {
    final context = Get.context;
    if (context == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (Get.context != null) {
          showWaitingAlert(
            userName: userName,
            appointmentId: appointmentId,
            alertDocId: alertDocId,
          );
        }
      });
      return;
    }

    try {
      final userVm = Provider.of<UserViewModel>(context, listen: false);
      if (userVm.userModel?.data.role != enumUserTypes.counselor.name) {
        return;
      }
    } catch (_) {
      return;
    }

    if (CallStateManager.isCallUiVisible) return;

    final name = userName.trim().isNotEmpty ? userName.trim() : 'User'.tr;
    final body = 'user_waiting_for_counselor_join'.trParams({'name': name});

    _showWaitingDialog(
      body: body,
      appointmentId: appointmentId,
      alertDocId: alertDocId,
    );
  }

  static void _showWaitingDialog({
    required String body,
    int? appointmentId,
    String? alertDocId,
  }) {
    void present() {
      if (_dialogOpen) {
        if (Get.isDialogOpen == true) {
          Get.back();
        }
      }

      _dialogOpen = true;
      _activeAlertDocId = alertDocId;

      Get.dialog(
        PopScope(
          canPop: false,
          child: AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.r),
            ),
            title: CustomText(
              text: 'User is waiting'.tr,
              fontSize: FontConstants.font_18,
              weight: FontWeightConstants.bold,
              color: Colors.black87,
            ),
            content: CustomText(
              text: body,
              fontSize: FontConstants.font_14,
              color: Colors.black87,
            ),
            actionsAlignment: MainAxisAlignment.spaceBetween,
            actions: [
              TextButton(
                onPressed: () async {
                  await CounselorWaitingAlertService.dismissAlert(
                    _activeAlertDocId,
                  );
                  _dialogOpen = false;
                  Get.back();
                },
                child: CustomText(
                  text: 'Close'.tr,
                  fontSize: FontConstants.font_14,
                  color: Colors.grey[700],
                ),
              ),
              SizedBox(
                width: 120.w,
                height: 40.h,
                child: CustomButton(
                  () async {
                    await CounselorWaitingAlertService.dismissAlert(
                      _activeAlertDocId,
                    );
                    _dialogOpen = false;
                    Get.back();
                    await _joinAppointment(appointmentId);
                  },
                  text: 'Join Now'.tr,
                  color: primaryColor,
                  textcolor: Colors.white,
                  fsize: FontConstants.font_14,
                ),
              ),
            ],
          ),
        ),
        barrierDismissible: false,
      ).whenComplete(() {
        _dialogOpen = false;
      });
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => present());
  }

  static Future<void> _joinAppointment(int? appointmentId) async {
    final context = Get.context;
    if (context == null || appointmentId == null) return;

    try {
      final provider = Provider.of<CounselorAppointmentProvider>(
        context,
        listen: false,
      );
      final userVm = Provider.of<UserViewModel>(context, listen: false);
      final token = userVm.userModel?.data.token ?? '';

      AppointmentData? appointment = provider.findById(appointmentId);
      appointment ??= await provider.fetchAppointmentById(
        appointmentId,
        token,
        context: context,
      );

      if (appointment == null) return;

      await CounselorAppointmentUiHelpers.startConsultNowSession(
        context,
        appointment,
      );
    } catch (e) {
      debugPrint('❌ user_waiting Join Now failed: $e');
    }
  }
}
