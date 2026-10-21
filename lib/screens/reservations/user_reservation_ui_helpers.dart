import 'package:deepinheart/Controller/Model/counselor_model.dart';
import 'package:deepinheart/Controller/Model/reservation_model.dart';
import 'package:deepinheart/Controller/Model/services_model.dart' show CounsultationMethod;
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/config/string_constants.dart';
import 'package:deepinheart/services/counselor_waiting_alert_service.dart';
import 'package:deepinheart/services/kst_date_time_service.dart';
import 'package:deepinheart/utils/display_name_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

/// Formatting and status helpers for user reservation details (Figma 510:1193).
abstract final class UserReservationUiHelpers {
  static bool get _isKorean => Get.locale?.languageCode == 'ko';

  /// Counselor display name for user-facing reservation UI.
  static String counselorDisplayName(Appointment appointment) {
    return DisplayNameHelper.preferNickname(
      appointment.counselor.nickName,
      appointment.counselor.name,
      fallback: 'Counselor'.tr,
    );
  }

  /// Client display name for counselor-facing waiting alerts.
  static String userDisplayName(Appointment appointment) {
    return DisplayNameHelper.preferNickname(
      appointment.user?.nickName,
      appointment.user?.name,
      fallback: 'User'.tr,
    );
  }

  /// Notifies the counselor that this user tapped Join Now and is waiting.
  static Future<void> notifyCounselorUserIsWaiting(
    Appointment appointment,
  ) async {
    final counselorId = appointment.counselor.id;
    if (counselorId <= 0) {
      debugPrint('❌ No counselor_id available to send user-waiting notification');
      return;
    }

    final userName = userDisplayName(appointment);

    await CounselorWaitingAlertService.publishUserWaiting(
      appointmentId: appointment.id,
      counselorId: counselorId,
      userName: userName,
    );

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiEndPoints.BASE_URL}send-notification'),
      );
      request.fields.addAll({
        'user_id': counselorId.toString(),
        'type': 'user_waiting',
        'appointment_id': appointment.id.toString(),
        'user_name': userName,
        'title_en': 'User is waiting',
        'body_en':
            '$userName is currently waiting for you to join the consultation.',
        'title_ko': '상담자 대기 중',
        'body_ko': '$userName님이 현재 상담 참여를 기다리고 있습니다.',
      });

      final response = await request.send();
      final responseBody = await response.stream.bytesToString();
      if (response.statusCode == 200) {
        debugPrint('✅ User waiting FCM sent to counselor: $responseBody');
      } else {
        debugPrint(
          '❌ Failed to send user-waiting FCM: ${response.statusCode} $responseBody',
        );
      }
    } catch (e) {
      debugPrint('❌ Error sending user-waiting FCM: $e');
    }
  }

  /// Counselor profile image URL for user-facing reservation UI.
  static String counselorAvatarUrl(Appointment appointment) {
    final raw = appointment.counselor.image.trim();
    if (raw.isEmpty) {
      return 'https://i.pravatar.cc/100?img=${appointment.counselor.id}';
    }
    return ApiEndPoints.fixApiUrl(raw);
  }

  /// Category id from appointment [category] name (fortune or counseling taxonomy).
  static int? categoryIdForAppointment(
    Appointment appointment,
    UserViewModel vm,
  ) {
    final data = vm.texnomyData;
    if (data == null) return null;

    final name = appointment.category.trim().toLowerCase();
    if (name.isEmpty) return null;

    for (final category in [
      ...data.fortune.categories,
      ...data.counseling.categories,
    ]) {
      if (category.name.trim().toLowerCase() == name) {
        return category.id;
      }
    }
    return null;
  }

  /// Section id for [CounselorDetailScreen] (specialty, category, or fortune/counseling).
  static int sectionIdForCounselorDetail(
    Appointment appointment,
    UserViewModel vm,
    CounselorData counselor,
  ) {
    if (counselor.specialties.isNotEmpty) {
      return counselor.specialties.first.id;
    }

    final data = vm.texnomyData;
    if (data == null) return 1;

    final categoryId = categoryIdForAppointment(appointment, vm);
    if (categoryId != null) {
      if (data.fortune.categories.any((c) => c.id == categoryId)) {
        return data.fortune.id;
      }
      if (data.counseling.categories.any((c) => c.id == categoryId)) {
        return data.counseling.id;
      }
    }

    return appointment.isTroat ? data.fortune.id : data.counseling.id;
  }

  /// Minimal counselor model when profile is not in local cache/API lists.
  static CounselorData counselorDataFromAppointment(Appointment appointment) {
    final c = appointment.counselor;
    final image =
        c.image.trim().isNotEmpty
            ? ApiEndPoints.fixApiUrl(c.image)
            : testuserprofile;

    return CounselorData(
      id: c.id,
      name: c.name,
      nickName: c.nickName,
      email: '',
      phone: 0,
      role: 'counselor',
      profileImage: image,
      document: '',
      socialType: '',
      providerId: '',
      gender: '',
      zip: '',
      address1: '',
      address2: '',
      introduction: '',
      specialties: const [],
      consultationMethod: CounsultationMethod(
        voiceCallAvailable: 0,
        voiceCallCoin: '0',
        videoCallAvailable: 0,
        videoCallCoin: '0',
        chatAvailable: 0,
        chatCoin: '0',
        taxInvoiceAvailable: 0,
      ),
      coins: 0,
      rating: 0,
      ratingCount: 0,
      isAvailable: true,
      isOnline: false,
      lastSeen: '',
    );
  }

  /// Start of the scheduled slot (date + time slot), or [reservation.start] as fallback.
  static DateTime? appointmentStartDateTime(
    Appointment appointment,
    Reservation reservation,
  ) {
    if (appointment.isConsultNow) {
      final fromDate = _calendarDateTime(appointment);
      return fromDate ?? reservation.start;
    }

    if (appointment.date == null) return reservation.start;

    try {
      final dateParts = appointment.date!.split('-');
      if (dateParts.length != 3) return reservation.start;

      final year = int.parse(dateParts[0]);
      final month = int.parse(dateParts[1]);
      final day = int.parse(dateParts[2]);

      if (appointment.timeSlot != null &&
          appointment.timeSlot!.displayTime.isNotEmpty) {
        final kst = KstDateTimeService.appointmentKstFromSlot(
          appointment.date!,
          appointment.timeSlot!.displayTime,
        );
        if (kst != null) return kst;
      }

      return KstDateTimeService.kstDateOnly(year, month, day);
    } catch (_) {
      return reservation.start;
    }
  }

  /// Human-readable countdown until [start] (days/hours/minutes, not total hours).
  static String formatRemainingUntilStart(DateTime start) {
    final difference = KstDateTimeService.remainingUntilKst(start);
    // Remaining > 0 while start is still in the future.
    if (difference.inMicroseconds <= 0) {
      return 'Ready to Join'.tr;
    }

    final days = difference.inDays;
    final hours = difference.inHours % 24;
    final minutes = difference.inMinutes % 60;
    final seconds = difference.inSeconds % 60;

    if (days > 0) {
      if (hours > 0 && minutes > 0) {
        return 'days_hours_minutes_remaining'.trParams({
          'days': '$days',
          'hours': '$hours',
          'minutes': '$minutes',
        });
      }
      if (hours > 0) {
        return 'days_hours_remaining'.trParams({
          'days': '$days',
          'hours': '$hours',
        });
      }
      return 'days_remaining'.trParams({'days': '$days'});
    }

    if (hours > 0) {
      return 'hours_minutes_remaining'.trParams({
        'hours': '$hours',
        'minutes': '$minutes',
      });
    }

    if (minutes > 0) {
      if (seconds > 0) {
        return 'minutes_seconds_remaining'.trParams({
          'minutes': '$minutes',
          'seconds': '$seconds',
        });
      }
      return 'minutes_remaining'.trParams({'minutes': '$minutes'});
    }

    if (seconds > 0) {
      return 'seconds_remaining'.trParams({'seconds': '$seconds'});
    }

    return 'Starting soon'.tr;
  }

  /// Suggested timer interval for UI countdown refresh.
  static Duration countdownRefreshInterval(
    Appointment appointment,
    Reservation reservation,
  ) {
    final start = appointmentStartDateTime(appointment, reservation);
    if (start == null) return const Duration(seconds: 30);

    final remaining = KstDateTimeService.remainingUntilKst(start);
    if (remaining.inHours < 24) return const Duration(seconds: 1);
    return const Duration(seconds: 30);
  }

  static String formatDate(Appointment appointment, Reservation reservation) {
    final dateTime =
        _calendarDateTime(appointment) ??
        appointmentStartDateTime(appointment, reservation) ??
        reservation.start;
    if (_isKorean) {
      return DateFormat('y년 M월 d일 EEEE', 'ko_KR').format(dateTime);
    }
    return DateFormat('EEEE, MMMM d, yyyy', 'en_US').format(dateTime);
  }

  /// Calendar day from API `Y-m-d` (plus start_time when present). Never uses today.
  static DateTime? _calendarDateTime(Appointment appointment) {
    final raw = appointment.date?.trim() ?? '';
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
    if (match == null) return null;

    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);

    final time = appointment.startTime?.trim() ?? '';
    if (time.isNotEmpty) {
      final parts = time.split(':');
      if (parts.length >= 2) {
        final hour = int.tryParse(parts[0]) ?? 0;
        final minute = int.tryParse(parts[1]) ?? 0;
        return DateTime(year, month, day, hour, minute);
      }
    }

    return DateTime(year, month, day);
  }

  /// Actual elapsed call time from `start_time`/`end_time` (seconds kept).
  /// Matches admin Coin History: `39sec` / `1 min 19sec` / `2 min`.
  static String? formatSpentCallTime(Appointment appointment) {
    if (!isFinishedSession(appointment)) return null;
    return formatElapsedClock(appointment.startTime, appointment.endTime);
  }

  static String? formatElapsedClock(String? startTime, String? endTime) {
    final start = _parseHms(startTime);
    final end = _parseHms(endTime);
    if (start == null || end == null) return null;

    var startDt = DateTime(2000, 1, 1, start.$1, start.$2, start.$3);
    var endDt = DateTime(2000, 1, 1, end.$1, end.$2, end.$3);
    // Overnight wrap only when end is before start. Equal clocks are 0 seconds.
    if (endDt.isBefore(startDt)) {
      endDt = endDt.add(const Duration(days: 1));
    }

    final seconds = endDt.difference(startDt).inSeconds;
    if (seconds <= 0) return '0sec';

    final minutes = seconds ~/ 60;
    final remainSeconds = seconds % 60;
    if (minutes > 0 && remainSeconds > 0) {
      return '$minutes min ${remainSeconds}sec';
    }
    if (minutes > 0) {
      return '$minutes min';
    }
    return '${remainSeconds}sec';
  }

  static (int hour, int minute, int second)? _parseHms(String? time) {
    if (time == null) return null;
    final trimmed = time.trim();
    if (trimmed.isEmpty) return null;
    final parts = trimmed.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    final second = parts.length >= 3 ? int.tryParse(parts[2]) ?? 0 : 0;
    return (hour, minute, second);
  }

  static String formatTimeRange(
    Appointment appointment,
    Reservation reservation,
  ) {
    final spent = formatSpentCallTime(appointment);
    if (spent != null) return spent;

    if (appointment.timeSlot != null &&
        appointment.timeSlot!.displayTime.isNotEmpty) {
      return appointment.timeSlot!.displayTime;
    }

    final start = reservation.start;
    final end = start.add(reservation.duration);
    if (_isKorean) {
      return '${DateFormat.jm('ko_KR').format(start)} - ${DateFormat.jm('ko_KR').format(end)}';
    }
    return '${DateFormat.jm().format(start)} - ${DateFormat.jm().format(end)}';
  }

  static String formatEstimatedTime(
    Appointment appointment,
    Reservation reservation,
  ) {
    if (appointment.isPending) return 'Undetermined'.tr;
    if (appointment.isConsultNow) return 'Immediate Consultation'.tr;

    final estimated = appointment.estimatedDurationMinutes;
    if (estimated != null && estimated > 0) {
      return '$estimated ${'minutes'.tr}';
    }

    final minutes = reservation.duration.inMinutes;
    if (minutes <= 0) return 'Undetermined'.tr;
    return '$minutes ${'minutes'.tr}';
  }

  static String formatMethodCoinsPerMinute(Appointment appointment) {
    if (appointment.methodCoins <= 0) {
      return 'Undetermined'.tr;
    }
    final formatted = NumberFormat('#,###').format(appointment.methodCoins);
    return '$formatted ${'coins/min'.tr}';
  }

  static String formatExpectedCoins(Appointment appointment) {
    if (appointment.isPending) {
      return 'Undetermined'.tr;
    }
    if (appointment.reservedCoins <= 0) {
      // New bookings hold nothing — billed during/after the consultation.
      if (appointment.status.toLowerCase() == 'upcoming') {
        return 'Charged during consultation'.tr;
      }
      return 'Undetermined'.tr;
    }
    final formatted = NumberFormat('#,###').format(appointment.reservedCoins);
    return '$formatted ${'coins'.tr}';
  }

  static bool isCanceledOrDeclined(Appointment appointment) {
    return appointment.isDeclined ||
        appointment.status.toLowerCase() == 'canceled';
  }

  /// Canceled without counselor refuse (e.g. counselor delete or user cancel).
  static bool isCanceledOnly(Appointment appointment) {
    return appointment.status.toLowerCase() == 'canceled' &&
        !appointment.isDeclined;
  }

  static bool isFinishedSession(Appointment appointment) {
    return appointment.isCompleted || appointment.isConfirmed;
  }

  /// Upcoming list/details: still open, not declined/canceled/settled.
  static bool isSessionStillUpcoming(Appointment appointment) {
    return appointment.status.toLowerCase() == 'upcoming' &&
        !appointment.isDeclined &&
        !isCanceledOnly(appointment) &&
        !isFinishedSession(appointment);
  }

  static bool canUserRate(Appointment appointment) {
    return isFinishedSession(appointment) && !isCanceledOrDeclined(appointment);
  }

  static String pastListStatusLabel(Appointment appointment) {
    if (appointment.isNoShow) return 'No Show'.tr;
    if (appointment.isDeclined) return 'Declined'.tr;
    if (isCanceledOnly(appointment)) return 'Cancel'.tr;
    if (isFinishedSession(appointment)) return 'Completed'.tr;
    return appointment.statusText.tr;
  }

  static String userStatusLabel(Appointment appointment) {
    if (appointment.isNoShow) return 'No Show'.tr;
    if (isFinishedSession(appointment)) return 'Completed'.tr;
    if (appointment.isDeclined) return 'Declined'.tr;
    if (isCanceledOnly(appointment)) return 'Cancel'.tr;
    if (appointment.isPending) return 'Reservation Pending'.tr;
    if (appointment.isAwaitingSession) return 'Accepted'.tr;
    if (appointment.isInProgress) return 'In Progress'.tr;
    return appointment.statusText.tr;
  }

  static String headerBadgeLabel(Appointment appointment, bool isUpcoming) {
    if (appointment.isDeclined) return 'Declined'.tr;
    if (isCanceledOnly(appointment)) return 'Cancel'.tr;
    if (isFinishedSession(appointment)) return 'Completed'.tr;
    if (appointment.isAwaitingSession) return 'Accepted'.tr;
    return 'Scheduled'.tr;
  }

  static bool headerBadgeIsConfirmed(Appointment appointment, bool isUpcoming) {
    if (!isUpcoming) return false;
    return appointment.isConfirmed;
  }

  static bool headerBadgeIsDeclined(Appointment appointment) {
    return appointment.isDeclined;
  }

  /// Red/inactive badge styling for decline or cancel (non-success end states).
  static bool headerBadgeIsInactive(Appointment appointment) {
    return appointment.isDeclined || isCanceledOnly(appointment);
  }

  static String consultationTypeLabel(Appointment appointment) {
    if (appointment.isConsultNow) return 'Immediate Consultation'.tr;
    if (appointment.isTroat) return 'Tarot Reading'.tr;
    return 'General Consultation'.tr;
  }

  static bool showCompletedFooter(Appointment appointment, bool isUpcoming) {
    if (isCanceledOrDeclined(appointment)) return false;
    return isFinishedSession(appointment);
  }

  static bool showPendingFooter(Appointment appointment, bool isUpcoming) {
    return isUpcoming && appointment.isPending && !appointment.isDeclined;
  }

  static bool showAcceptedBanner(
    Appointment appointment,
    bool isUpcoming,
  ) {
    return isUpcoming &&
        !isFinishedSession(appointment) &&
        !appointment.isDeclined &&
        !isCanceledOnly(appointment) &&
        !appointment.isPending &&
        appointment.isAwaitingSession;
  }

  static bool showConfirmedBanner(
    Appointment appointment,
    bool isUpcoming,
  ) {
    return isUpcoming &&
        !isFinishedSession(appointment) &&
        !appointment.isDeclined &&
        !isCanceledOnly(appointment) &&
        !appointment.isPending &&
        appointment.isConfirmed;
  }

  /// Whether Join Now should appear (status allows); enable separately via [canUserJoin].
  static bool shouldShowJoinNowButton(
    Appointment appointment,
    Reservation reservation,
  ) {
    if (isFinishedSession(appointment) || appointment.isDeclined) return false;
    if (isCanceledOnly(appointment)) return false;
    if (!reservation.isUpcoming && !isSessionStillUpcoming(appointment)) {
      return false;
    }

    final isScheduledJoinable =
        appointment.isAppointment &&
        (appointment.isConfirmed || appointment.isAccepted) &&
        appointment.status.toLowerCase() == 'upcoming';

    final isConsultNowJoinable =
        appointment.isConsultNow &&
        appointment.counselorStatus.toLowerCase() == 'accept' &&
        appointment.status.toLowerCase() == 'upcoming';

    return isScheduledJoinable || isConsultNowJoinable;
  }

  static String acceptedBannerMessage(Appointment appointment) {
    final name = counselorDisplayName(appointment);
    final minutes = appointment.estimatedDurationMinutes;
    if (minutes != null && minutes > 0 && appointment.reservedCoins > 0) {
      final formattedCoins = NumberFormat('#,###').format(
        appointment.reservedCoins,
      );
      return 'counselor_accepted_reservation_detail'.trParams({
        'name': name,
        'minutes': '$minutes',
        'coins': formattedCoins,
      });
    }
    return 'counselor_accepted_reservation'.trParams({'name': name});
  }

  static bool showDeclinedFooter(Appointment appointment) {
    return appointment.isDeclined;
  }

  static bool showCanceledFooter(Appointment appointment) {
    return isCanceledOnly(appointment);
  }

  static String declineMessage(Appointment appointment) {
    final reason = appointment.declineReason?.trim();
    if (reason != null && reason.isNotEmpty) {
      return reason;
    }
    return 'The counselor declined this reservation.'.tr;
  }

  static String canceledMessage(Appointment appointment) {
    return 'This reservation was cancelled.'.tr;
  }

  static String timeUntilLabel(
    Appointment appointment,
    Reservation reservation,
  ) {
    if (isFinishedSession(appointment) || !reservation.isUpcoming) {
      return 'Completed'.tr;
    }

    if (appointment.isConsultNow) {
      if (appointment.counselorStatus.toLowerCase() == 'accept' &&
          appointment.status.toLowerCase() == 'upcoming') {
        return 'Ready to Join'.tr;
      }
      if (appointment.isPending) {
        return 'Waiting for counselor...'.tr;
      }
      return appointment.statusText.tr;
    }

    final start = appointmentStartDateTime(appointment, reservation);
    if (start == null) return appointment.statusText.tr;

    return formatRemainingUntilStart(start);
  }

  /// Whether the footer should show the countdown chip (upcoming scheduled/consult).
  static bool shouldShowCountdownChip(
    Appointment appointment,
    Reservation reservation,
  ) {
    if (!reservation.isUpcoming || appointment.isDeclined) return false;
    if (isFinishedSession(appointment)) return false;
    if (appointment.isConsultNow) {
      return appointment.isPending ||
          (appointment.counselorStatus.toLowerCase() == 'accept' &&
              appointment.status.toLowerCase() == 'upcoming');
    }
    return appointment.isAppointment && appointment.date != null;
  }

  static bool isAppointmentTimeReached(
    Appointment appointment,
    Reservation reservation,
  ) {
    final start = appointmentStartDateTime(appointment, reservation);
    if (start == null) return false;
    // Join when start is now or past (remaining <= 0).
    return KstDateTimeService.remainingUntilKst(start).inMicroseconds <= 0;
  }

  static bool canUserJoin(Appointment appointment, Reservation reservation) {
    if (isFinishedSession(appointment) || appointment.isDeclined) return false;
    if (isCanceledOnly(appointment)) return false;

    final isScheduledAppointmentReady =
        appointment.isAppointment &&
        isAppointmentTimeReached(appointment, reservation) &&
        (appointment.isConfirmed || appointment.isAccepted);

    final isConsultNowReady =
        appointment.isConsultNow &&
        appointment.counselorStatus.toLowerCase() == 'accept' &&
        appointment.status.toLowerCase() == 'upcoming';

    return isScheduledAppointmentReady || isConsultNowReady;
  }

  static Appointment? findAppointment(
    List<ReservationGroup> groups,
    int appointmentId,
  ) {
    for (final group in groups) {
      for (final apt in group.appointments) {
        if (apt.id == appointmentId) return apt;
      }
    }
    return null;
  }

  /// Collapse duplicate Consult Now attempts for the same counselor.
  /// Scheduled appointments are left as single items (attemptCount = 1).
  /// Order follows first occurrence of each group in [appointments].
  static List<ConsultNowGroupedItem> groupUpcomingAppointments(
    List<Appointment> appointments,
  ) {
    final consultBuckets = <String, List<Appointment>>{};
    for (final apt in appointments) {
      if (!apt.isConsultNow) continue;
      final key = _consultNowGroupKey(apt);
      consultBuckets.putIfAbsent(key, () => []).add(apt);
    }

    final result = <ConsultNowGroupedItem>[];
    final emittedKeys = <String>{};

    for (final apt in appointments) {
      if (!apt.isConsultNow) {
        result.add(ConsultNowGroupedItem(appointment: apt, attemptCount: 1));
        continue;
      }

      final key = _consultNowGroupKey(apt);
      if (emittedKeys.contains(key)) continue;
      emittedKeys.add(key);

      final bucket = consultBuckets[key]!;
      result.add(
        ConsultNowGroupedItem(
          appointment: _pickConsultNowRepresentative(bucket),
          attemptCount: bucket.length,
        ),
      );
    }

    return result;
  }

  /// All open Consult Now for the same counselor merge into one card.
  static String _consultNowGroupKey(Appointment appointment) {
    return '${appointment.counselor.id}';
  }

  /// Newest open row by id so Join Now uses the latest method/channel
  /// (matches counselor card after consult_now grouping).
  static Appointment _pickConsultNowRepresentative(List<Appointment> list) {
    return list.reduce((a, b) => a.id >= b.id ? a : b);
  }
}

/// One Upcoming list row after Consult Now duplicate collapsing.
class ConsultNowGroupedItem {
  final Appointment appointment;
  final int attemptCount;

  const ConsultNowGroupedItem({
    required this.appointment,
    required this.attemptCount,
  });
}
