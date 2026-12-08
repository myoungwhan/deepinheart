import 'package:deepinheart/Controller/Viewmodel/counselor_appointment_provider.dart';
import 'package:deepinheart/config/agora_config.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/screens/calls/chat_screen.dart';
import 'package:deepinheart/screens/reservations/user_reservation_ui_helpers.dart';
import 'package:deepinheart/screens_consoler/models/appointment_model.dart';
import 'package:deepinheart/services/counselor_waiting_alert_service.dart';
import 'package:deepinheart/services/kst_date_time_service.dart';
import 'package:deepinheart/utils/call_channel_helper.dart';
import 'package:deepinheart/utils/call_engine_selector.dart';
import 'package:deepinheart/utils/display_name_helper.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// Shared formatting and datetime helpers for counselor appointment UI.
abstract final class CounselorAppointmentUiHelpers {
  /// Notifies the client that the counselor is waiting to join a reservation or Immediate Consultation.
  /// If the user is already on the call UI, [CounselorWaitingNotificationHandler] skips the modal.
  static Future<void> notifyUserCounselorIsWaiting(
    AppointmentData appointment,
  ) async {
    final userId = appointment.user?.id;
    if (userId == null || userId <= 0) {
      debugPrint('❌ No user_id available to send waiting notification');
      return;
    }

    final counselorName =
        DisplayNameHelper.preferNickname(
          appointment.counselor.nickName,
          appointment.counselor.name,
          fallback: 'Counselor'.tr,
        );

    // Primary: realtime Firestore alert (works even when FCM token is missing).
    await CounselorWaitingAlertService.publishWaiting(
      appointmentId: appointment.id,
      userId: userId,
      counselorName: counselorName,
    );

    // Secondary: FCM push for background / locked / killed devices.
    // Backend localizes title/body for the target user (EN/KO via country_code).
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiEndPoints.BASE_URL}send-notification'),
      );
      request.fields.addAll({
        'user_id': userId.toString(),
        'type': 'counselor_waiting',
        'appointment_id': appointment.id.toString(),
        'counselor_name': counselorName,
        'title_en': 'Counselor is waiting',
        'body_en':
            'Counselor $counselorName is currently waiting for you to join the consultation.',
        'title_ko': '상담사 대기 중',
        'body_ko': '상담사 $counselorName님이 현재 당신의 상담 참여를 기다리고 있습니다.',
      });

      final response = await request.send();
      final responseBody = await response.stream.bytesToString();
      if (response.statusCode == 200) {
        debugPrint('✅ Counselor waiting FCM sent: $responseBody');
      } else {
        debugPrint(
          '❌ Failed to send waiting FCM: ${response.statusCode} $responseBody',
        );
      }
    } catch (e) {
      debugPrint('❌ Error sending waiting FCM: $e');
    }
  }
  static DateTime? appointmentStartDateTime(AppointmentData appointment) {
    if (appointment.date == null) return null;

    try {
      if (appointment.timeSlot != null) {
        return KstDateTimeService.appointmentKstFromSlot(
          appointment.date!,
          appointment.timeSlot!.displayTime,
        );
      }
      if (appointment.startTime != null) {
        final parsed = KstDateTimeService.parseTimeString(appointment.startTime!);
        if (parsed == null) return null;
        return KstDateTimeService.appointmentKst(
          appointment.date!,
          parsed.$1,
          parsed.$2,
        );
      }

      final dateParts = appointment.date!.split('-');
      if (dateParts.length != 3) return null;
      return KstDateTimeService.kstDateOnly(
        int.parse(dateParts[0]),
        int.parse(dateParts[1]),
        int.parse(dateParts[2]),
      );
    } catch (_) {
      return null;
    }
  }

  static (int hour, int minute)? _parseTimeString(String timeStr) =>
      KstDateTimeService.parseTimeString(timeStr);

  static String formatBookingDateTime(AppointmentData appointment) {
    if (appointment.isConsultNow) {
      return 'Immediate Consultation'.tr;
    }

    final start = appointmentStartDateTime(appointment);
    if (start != null) {
      return DateFormat('MMM d, yyyy HH:mm').format(start);
    }

    return appointment.displayDateTime;
  }

  static String formatConfirmedDate(AppointmentData appointment) {
    final raw = appointment.date;
    if (raw == null || raw.isEmpty) return '—';

    try {
      // Split components to avoid UTC→local timezone shift from DateTime.parse.
      final parts = raw.split('-');
      if (parts.length == 3) {
        final year = int.parse(parts[0]);
        final month = int.parse(parts[1]);
        final day = int.parse(parts[2]);
        return DateFormat('EEEE, MMM d, yyyy').format(DateTime(year, month, day));
      }
      return raw;
    } catch (_) {
      return raw;
    }
  }

  static String formatTimeRange(AppointmentData appointment) {
    if (appointment.isCompleted) {
      final spent = UserReservationUiHelpers.formatElapsedClock(
        appointment.startTime,
        appointment.endTime,
      );
      if (spent != null) return spent;
    }

    if (appointment.timeSlot != null &&
        appointment.timeSlot!.displayTime.isNotEmpty) {
      return appointment.timeSlot!.displayTime;
    }

    if (appointment.startTime != null && appointment.endTime != null) {
      return '${appointment.startTime} - ${appointment.endTime}';
    }

    if (appointment.startTime != null) {
      return appointment.startTime!;
    }

    return '—';
  }

  static int? durationMinutes(AppointmentData appointment) {
    final estimated = appointment.estimatedDurationMinutes;
    if (estimated != null && estimated > 0) {
      return estimated;
    }

    if (appointment.startTime != null && appointment.endTime != null) {
      try {
        final start = _parseTimeString(appointment.startTime!);
        final end = _parseTimeString(appointment.endTime!);
        if (start == null || end == null) return null;
        final startTotal = start.$1 * 60 + start.$2;
        final endTotal = end.$1 * 60 + end.$2;
        final diff = endTotal - startTotal;
        return diff > 0 ? diff : null;
      } catch (_) {
        return null;
      }
    }

    if (appointment.timeSlot != null) {
      final parts = appointment.timeSlot!.displayTime.split(' - ');
      if (parts.length == 2) {
        final start = _parseTimeString(parts[0].trim());
        final end = _parseTimeString(parts[1].trim());
        if (start != null && end != null) {
          final startTotal = start.$1 * 60 + start.$2;
          final endTotal = end.$1 * 60 + end.$2;
          final diff = endTotal - startTotal;
          return diff > 0 ? diff : null;
        }
      }
    }

    return null;
  }

  static String formatDurationLabel(AppointmentData appointment) {
    final minutes = durationMinutes(appointment);
    if (minutes == null) return '—';
    if (minutes >= 60) {
      final hours = minutes ~/ 60;
      final mins = minutes % 60;
      if (mins == 0) return '$hours ${'hours'.tr}';
      return '$hours ${'hours'.tr} $mins ${'minutes'.tr}';
    }
    return '$minutes ${'minutes'.tr}';
  }

  static String formatCoins(int coins) {
    final formatted = NumberFormat('#,###').format(coins);
    return '$formatted ${'coins'.tr}';
  }

  /// Estimated coins for a duration preview (method_coins × minutes).
  /// Not charged at accept — billed during/after the consultation.
  static int estimatedReservedCoins(
    AppointmentData appointment,
    int minutes,
  ) {
    if (minutes <= 0) return 0;
    if (appointment.methodCoins > 0) {
      return appointment.methodCoins * minutes;
    }
    final initial = durationMinutes(appointment) ?? 30;
    if (initial > 0) {
      return ((appointment.reservedCoins / initial) * minutes).round();
    }
    return appointment.reservedCoins;
  }

  /// Countdown chip label using KST (e.g. "4d 18h left", "37m left").
  static String timeUntilReservationLabel(AppointmentData appointment) {
    final start = appointmentStartDateTime(appointment);
    if (start == null) return appointment.statusText.tr;

    final difference = KstDateTimeService.remainingUntilKst(start);
    if (difference.inMicroseconds <= 0) return 'Ready to Join'.tr;

    final days = difference.inDays;
    final hours = difference.inHours % 24;
    final minutes = difference.inMinutes % 60;

    if (days > 0) {
      if (hours > 0) {
        return '${days}d ${hours}h ${'left'.tr}';
      }
      return '${days}d ${'left'.tr}';
    }
    if (hours > 0) {
      return '${hours}h ${minutes}m ${'left'.tr}';
    }
    if (minutes > 0) {
      return '${minutes}m ${'left'.tr}';
    }
    return 'Starting soon'.tr;
  }

  /// Chip color for remaining time (KST-based).
  static Color remainingTimeColor(
    AppointmentData appointment, {
    required Color fallback,
  }) {
    final start = appointmentStartDateTime(appointment);
    if (start == null) return fallback;

    final difference = KstDateTimeService.remainingUntilKst(start);
    if (difference.inMicroseconds <= 0) return Colors.blue;
    if (difference.inHours < 1) return Colors.orange;
    if (difference.inHours < 24) return greenColor;
    return Colors.grey;
  }

  static String consultationTypeLabel(AppointmentData appointment) {
    if (appointment.isConsultNow) return 'Immediate Consultation'.tr;
    if (appointment.isTroat) return 'Tarot Reading'.tr;
    return 'Scheduled Consultation'.tr;
  }

  static String confirmedConsultationTypeLabel(AppointmentData appointment) {
    if (appointment.isConsultNow) return 'Immediate Consultation'.tr;
    if (appointment.isTroat) return 'Tarot Reading'.tr;
    return 'General Consultation'.tr;
  }

  static String? categorySubtitle(AppointmentData appointment) {
    if (appointment.category != null && appointment.category!.isNotEmpty) {
      return appointment.category;
    }
    return null;
  }

  static bool isAppointmentTimeReached(AppointmentData appointment) {
    final start = appointmentStartDateTime(appointment);
    if (start == null) return false;
    // Join when start is now or past (remaining <= 0).
    return KstDateTimeService.remainingUntilKst(start).inMicroseconds <= 0;
  }

  /// Whether Join Now should appear (status allows); enable separately via [canCounselorJoin].
  static bool shouldShowJoinNowButton(AppointmentData appointment) {
    if (appointment.isCompleted || appointment.isDeclined) return false;

    final isScheduledJoinable =
        appointment.type.toLowerCase() == 'appointment' &&
        (appointment.isConfirmed || appointment.isAccepted) &&
        appointment.status.toLowerCase() == 'upcoming';

    final isConsultNowJoinable =
        appointment.type.toLowerCase() == 'consult_now' &&
        appointment.counselorStatus.toLowerCase() == 'accept' &&
        appointment.status.toLowerCase() == 'upcoming';

    return isScheduledJoinable || isConsultNowJoinable;
  }

  static Duration countdownRefreshInterval(AppointmentData appointment) {
    final start = appointmentStartDateTime(appointment);
    if (start == null) return const Duration(seconds: 30);

    final remaining = KstDateTimeService.remainingUntilKst(start);
    if (remaining.inHours < 24) return const Duration(seconds: 1);
    return const Duration(seconds: 30);
  }

  /// Reservation-tab rows the counselor may delete (pending/accepted open).
  static bool canDeleteReservation(AppointmentData appointment) {
    if (appointment.isCompleted || appointment.isDeclined) return false;
    final status = appointment.status.toLowerCase();
    if (status == 'canceled' || status == 'cancelled' || status == 'confirmed') {
      return false;
    }
    // Open upcoming scheduled or consult_now (pending or accepted).
    return status == 'upcoming' &&
        (appointment.isPending ||
            appointment.isAccepted ||
            appointment.isInProgress);
  }

  static bool canCounselorJoin(AppointmentData appointment) {
    final isScheduledAppointmentReady =
        appointment.type.toLowerCase() == 'appointment' &&
        isAppointmentTimeReached(appointment) &&
        (appointment.isConfirmed || appointment.isAccepted);

    final isConsultNowReady =
        appointment.type.toLowerCase() == 'consult_now' &&
        appointment.counselorStatus.toLowerCase() == 'accept' &&
        appointment.status.toLowerCase() == 'upcoming';

    return isScheduledAppointmentReady || isConsultNowReady;
  }

  /// Prefer the newest open consult_now for this client so Join uses the
  /// user's latest `chanel_id` / method after a fresh Consult Now create.
  static Future<AppointmentData> resolveLatestOpenConsultNow(
    BuildContext context,
    AppointmentData appointment,
  ) async {
    if (!appointment.isConsultNow) return appointment;
    if (!context.mounted) return appointment;

    try {
      final provider = context.read<CounselorAppointmentProvider>();
      await provider.fetchAppointmentsSilently(context);
      if (!context.mounted) return appointment;

      final clientId = appointment.user?.id ?? 0;
      AppointmentData? newest;
      for (final a in provider.appointments) {
        if (!a.isConsultNow) continue;
        final status = a.status.toLowerCase();
        if (status == 'confirmed' ||
            status == 'canceled' ||
            status == 'cancelled') {
          continue;
        }
        if (clientId > 0) {
          if ((a.user?.id ?? 0) != clientId) continue;
        } else if (a.id != appointment.id) {
          continue;
        }
        if (newest == null || a.id > newest.id) {
          newest = a;
        }
      }

      if (newest != null && newest.id != appointment.id) {
        debugPrint(
          '📞 Counselor join resolved consult_now '
          '${appointment.id} → ${newest.id} '
          '(${newest.method}, ${newest.chanelId})',
        );
        return newest;
      }
    } catch (e) {
      debugPrint('⚠️ resolveLatestOpenConsultNow failed: $e');
    }
    return appointment;
  }

  /// Opens video, voice, or chat for a consultation session.
  static Future<void> startConsultNowSession(
    BuildContext context,
    AppointmentData appointment,
  ) async {
    final apt = await resolveLatestOpenConsultNow(context, appointment);

    if (apt.isConsultNow && !apt.isAccepted) {
      UIHelper.showMySnak(
        message: 'Please accept the consultation first'.tr,
        isError: true,
      );
      return;
    }
    if (!canCounselorJoin(apt) && apt.isConsultNow) {
      UIHelper.showMySnak(
        message: 'Please accept the consultation first'.tr,
        isError: true,
      );
      return;
    }

    // Notify user (scheduled + Immediate Consultation). Modal skipped if already on call UI.
    await notifyUserCounselorIsWaiting(apt);

    final channelName = resolveCallChannelName(
      chanelId: apt.chanelId,
      appointmentId: apt.id,
      type: apt.type,
    );
    final userId = AgoraConfig.generateUserId();
    final clientName =
        apt.user?.displayName.isNotEmpty == true
            ? apt.user!.displayName
            : 'Client';
    final counselorRate =
        apt.reservedCoins > 0 ? apt.reservedCoins.toDouble() : 50.0;

    debugPrint(
      '📞 Counselor starting session channel=$channelName '
      'appointmentId=${apt.id} method=${apt.method}',
    );

    final method = apt.method.toLowerCase();
    if (method == 'video_call') {
      await CallEngineSelector.navigateToVideoCall(
        counselorName: clientName,
        channelName: channelName,
        userId: userId,
        counselorRate: counselorRate,
        appointmentId: apt.id,
        isCounselor: true,
        isTroat: apt.isTroat,
      );
      return;
    }

    if (method == 'voice_call') {
      await CallEngineSelector.navigateToVoiceCall(
        counselorName: clientName,
        channelName: channelName,
        userId: userId,
        counselorRate: counselorRate,
        appointmentId: apt.id,
        isCounselor: true,
        isTroat: apt.isTroat,
      );
      return;
    }

    if (method == 'chat') {
      await Get.to(
        () => ChatScreen(
          isCounselor: true,
          counselorName: clientName,
          channelName: channelName,
          userId: userId,
          counselorRate: counselorRate,
          appointmentId: apt.id,
          isTroat: apt.isTroat,
        ),
      );
      return;
    }

    await CallEngineSelector.navigateToVideoCall(
      counselorName: clientName,
      channelName: channelName,
      userId: userId,
      counselorRate: counselorRate,
      appointmentId: apt.id,
      isCounselor: true,
      isTroat: apt.isTroat,
    );
  }

  /// Card/body tap for immediate consultations — never opens booking detail screens.
  static Future<void> handleConsultNowBodyTap(
    BuildContext context,
    AppointmentData appointment, {
    required VoidCallback showAcceptDialog,
  }) async {
    // Finished sessions use status confirmed/completed; never re-enter a call.
    if (appointment.isCompleted) {
      return;
    }

    if (canCounselorJoin(appointment)) {
      await startConsultNowSession(context, appointment);
      return;
    }

    if (appointment.isPending) {
      showAcceptDialog();
      return;
    }

    // Accepted but not yet joinable (should be rare for consult_now).
    // Do not start when isConfirmed — that means the session is already completed.
    if (appointment.isAccepted &&
        appointment.status.toLowerCase() == 'upcoming') {
      await startConsultNowSession(context, appointment);
    }
  }
}
