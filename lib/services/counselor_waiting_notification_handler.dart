import 'package:deepinheart/Controller/Model/reservation_model.dart';
import 'package:deepinheart/Controller/Viewmodel/booking_viewmodel.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/screens/reservations/reservation_screen.dart';
import 'package:deepinheart/screens/reservations/user_reservation_ui_helpers.dart';
import 'package:deepinheart/screens/reservations/views/user_reservation_details_screen.dart';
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

/// Forced waiting dialog for the end-user when counselor joins a scheduled call.
abstract final class CounselorWaitingNotificationHandler {
  static bool _dialogOpen = false;
  static String? _activeAlertDocId;

  static void handleRemoteMessage(RemoteMessage message) {
    final data = message.data;
    // Prefer typed payload; also accept matching title as fallback.
    final type = data['type']?.toString();
    final title = (message.notification?.title ?? data['title'] ?? '')
        .toString();
    final isWaiting =
        type == 'counselor_waiting' ||
        title.contains('Counselor is waiting') ||
        title.contains('상담사 대기');

    if (!isWaiting) return;

    final name = (data['counselor_name'] ?? '').toString().trim();
    final appointmentId = int.tryParse(
      (data['appointment_id'] ?? '').toString(),
    );

    showWaitingAlert(
      counselorName: name,
      appointmentId: appointmentId,
    );
  }

  /// Shared entry for FCM and Firestore alerts.
  static void showWaitingAlert({
    required String counselorName,
    int? appointmentId,
    String? alertDocId,
  }) {
    final context = Get.context;
    if (context == null) {
      // Retry once after frame when providers/nav are ready.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (Get.context != null) {
          showWaitingAlert(
            counselorName: counselorName,
            appointmentId: appointmentId,
            alertDocId: alertDocId,
          );
        }
      });
      return;
    }

    try {
      final userVm = Provider.of<UserViewModel>(context, listen: false);
      if (userVm.userModel?.data.role == enumUserTypes.counselor.name) {
        return;
      }
    } catch (_) {}

    // Already on video/voice/chat — do not overlay Join Now.
    if (CallStateManager.isCallUiVisible) return;

    final name =
        counselorName.trim().isNotEmpty ? counselorName.trim() : 'Counselor'.tr;
    // Always localize dialog body from app locale (do not use FCM English body).
    final body = 'counselor_waiting_for_user_join'.trParams({'name': name});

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
              text: 'Counselor is waiting'.tr,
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
                    await _openAppointment(appointmentId);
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

  static Future<void> _openAppointment(int? appointmentId) async {
    final context = Get.context;
    if (context == null || appointmentId == null) {
      Get.to(() => const ReservationScreen());
      return;
    }

    try {
      final booking = Provider.of<BookingViewmodel>(context, listen: false);
      await booking.fetchReservations(status: 'upcoming');

      Appointment? appointment = UserReservationUiHelpers.findAppointment(
        [...booking.upcomingReservations, ...booking.pastReservations],
        appointmentId,
      );

      // If upcoming miss (stale date filter / race), also load past then by-id.
      if (appointment == null) {
        await booking.fetchReservations(status: 'past');
        appointment = UserReservationUiHelpers.findAppointment(
          [...booking.upcomingReservations, ...booking.pastReservations],
          appointmentId,
        );
      }

      appointment ??= await _fetchAppointmentById(booking, appointmentId);

      if (appointment == null) {
        Get.to(() => const ReservationScreen());
        return;
      }

      Get.to(
        () => UserReservationDetailsScreen(
          reservation: appointment!.toLegacyReservation(),
          appointment: appointment,
        ),
      );
    } catch (_) {
      Get.to(() => const ReservationScreen());
    }
  }

  /// Direct fetch so waiting Join Now can open the accepted consult_now id.
  static Future<Appointment?> _fetchAppointmentById(
    BookingViewmodel booking,
    int appointmentId,
  ) async {
    try {
      final token = booking.userViewModel.userModel?.data.token;
      if (token == null || token.isEmpty) return null;

      final response = await booking.apiClient.request(
        url: '${ApiEndPoints.BASE_URL}appointment/$appointmentId',
        method: 'GET',
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response != null &&
          response['success'] == true &&
          response['data'] != null) {
        return Appointment.fromJson(
          Map<String, dynamic>.from(response['data'] as Map),
        );
      }
    } catch (e) {
      debugPrint('❌ waiting Join Now fetch appointment/$appointmentId: $e');
    }
    return null;
  }
}
