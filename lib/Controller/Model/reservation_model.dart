// reservation.dart
import 'package:deepinheart/services/kst_date_time_service.dart';
import 'package:deepinheart/utils/bool_parse_helper.dart';

class Reservation {
  final String name;
  final String avatarUrl;
  final DateTime start;
  final Duration duration;
  final String method;
  final bool isUpcoming;

  Reservation({
    required this.name,
    required this.avatarUrl,
    required this.start,
    required this.duration,
    required this.method,
    this.isUpcoming = true,
  });
}

// API Response Models
class ReservationGroup {
  final String title;
  final List<Appointment> appointments;

  ReservationGroup({required this.title, required this.appointments});

  factory ReservationGroup.fromJson(Map<String, dynamic> json) {
    return ReservationGroup(
      title: json['title'] ?? '',
      appointments:
          (json['appointments'] as List<dynamic>?)
              ?.map((appointment) => Appointment.fromJson(appointment))
              .toList() ??
          [],
    );
  }
}

class Appointment {
  final int id;
  final int? serviceId;
  final int? sectionId;
  final String? date; // Nullable for consult_now appointments
  final String status;
  final String counselorStatus;
  final String method;
  final String? consultationContent;
  final String type; // 'appointment' or 'consult_now'
  final String? startTime;
  final String? endTime;
  final int reservedCoins;
  final int methodCoins;
  final int? estimatedDurationMinutes;
  final String? declineReason;
  final String chanelId;
  final bool isTroat;
  final Counselor counselor;
  final Counselor? user; // User who booked the appointment
  final TimeSlotInfo? timeSlot; // Nullable for consult_now appointments
  // rating
  final double? rating;
  final String category;

  Appointment({
    required this.id,
    this.serviceId,
    this.sectionId,
    this.date,
    required this.status,
    required this.counselorStatus,
    required this.method,
    this.consultationContent,
    required this.type,
    this.startTime,
    this.endTime,
    required this.reservedCoins,
    this.methodCoins = 0,
    this.estimatedDurationMinutes,
    this.declineReason,
    required this.chanelId,
    required this.counselor,
    this.user,
    this.timeSlot,
    this.rating,
    this.category = '',
    required this.isTroat,
  });

  factory Appointment.fromJson(Map<String, dynamic> json) {
    return Appointment(
      id: json['id'] ?? 0,
      serviceId: json['service_id'],
      sectionId: json['section_id'],
      date: json['date'],
      status: json['status'] ?? '',
      counselorStatus: json['counselor_status'] ?? 'pending',
      method: json['method'] ?? '',
      consultationContent: json['counsultaion_content'],
      type: json['type'] ?? 'appointment',
      startTime: json['start_time'],
      endTime: json['end_time'],
      reservedCoins: json['reserved_coins'] ?? 0,
      methodCoins: json['method_coins'] ?? 0,
      estimatedDurationMinutes: json['estimated_duration_minutes'] != null
          ? int.tryParse('${json['estimated_duration_minutes']}')
          : null,
      declineReason: json['decline_reason']?.toString(),
      chanelId: json['chanel_id'] ?? '',
      isTroat: parseApiBool(json['is_tarot']),
      counselor: Counselor.fromJson(json['counselor'] ?? {}),
      user:
          json.containsKey('user') && json['user'] != null
              ? Counselor.fromJson(json['user'])
              : null,
      timeSlot:
          json.containsKey('time_slot') && json['time_slot'] != null
              ? TimeSlotInfo.fromJson(json['time_slot'])
              : null,
      rating:
          json['rating'] != null
              ? double.tryParse(json['rating'].toString()) ?? 0.0
              : null,
      category: json['category'] ?? '',
    );
  }

  // Helper getters
  bool get isPending => counselorStatus.toLowerCase() == 'pending';
  bool get isAccepted => counselorStatus.toLowerCase() == 'accept';
  bool get isDeclined => counselorStatus.toLowerCase() == 'decline';
  /// Finished consultations are stored as [status] == confirmed in the API.
  bool get isCompleted =>
      status.toLowerCase() == 'confirmed' ||
      status.toLowerCase() == 'completed';
  bool get isInProgress => counselorStatus.toLowerCase() == 'in_progress';
  bool get isConfirmed => status.toLowerCase() == 'confirmed';
  bool get isNoShow => status.toLowerCase() == 'no_show';
  bool get isAwaitingSession =>
      isAccepted && status.toLowerCase() == 'upcoming';
  bool get isConsultNow => type.toLowerCase() == 'consult_now';
  bool get isAppointment => type.toLowerCase() == 'appointment';
  bool get isRated => rating != null && rating! > 0;

  String get statusText {
    if (isNoShow) return 'No Show';
    if (isCompleted) return 'Completed';
    if (isInProgress) return 'In Progress';
    if (isConfirmed) return 'Confirmed';
    if (isAwaitingSession) return 'Accepted';
    if (isPending) return 'Pending';
    if (isDeclined) return 'Declined';
    if (status.toLowerCase() == 'canceled') return 'Cancel';
    return counselorStatus;
  }

  String get methodText {
    switch (method.toLowerCase()) {
      case 'video_call':
        return 'Video Call';
      case 'voice_call':
        return 'Voice Call';
      case 'chat':
        return 'Chat';
      default:
        return method;
    }
  }

  String get displayDateTime {
    try {
      if (isConsultNow) {
        return 'Immediate Consultation';
      }
      if (date != null && timeSlot != null) {
        final dateTime = DateTime.parse(date!);
        final months = [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'May',
          'Jun',
          'Jul',
          'Aug',
          'Sep',
          'Oct',
          'Nov',
          'Dec',
        ];
        return '${months[dateTime.month - 1]} ${dateTime.day}, ${timeSlot!.displayTime}';
      }
      return date ?? 'No date';
    } catch (e) {
      return date ?? 'No date';
    }
  }

  // Convert to legacy Reservation format for compatibility
  Reservation toLegacyReservation() {
    // Parse date and time
    DateTime appointmentDateTime;

    if (isConsultNow) {
      appointmentDateTime = _consultNowDateTime();
    } else if (date != null && timeSlot != null) {
      try {
        final kst = KstDateTimeService.appointmentKstFromSlot(
          date!,
          timeSlot!.displayTime,
        );
        appointmentDateTime = kst ?? KstDateTimeService.nowKst();
      } catch (e) {
        appointmentDateTime = KstDateTimeService.nowKst();
      }
    } else {
      appointmentDateTime = KstDateTimeService.nowKst();
    }

    final duration = _resolveReservationDuration();

    // User app lists/details show the counselor; `user` is the booking client.
    return Reservation(
      name: counselor.displayName,
      avatarUrl:
          counselor.image.isNotEmpty
              ? counselor.image
              : 'https://i.pravatar.cc/100?img=${counselor.id}',
      start: appointmentDateTime,
      duration: duration,
      method: methodText,
      isUpcoming: status.toLowerCase() == 'upcoming' && !isDeclined && !isCompleted,
    );
  }

  Duration _resolveReservationDuration() {
    final estimated = estimatedDurationMinutes;
    if (estimated != null && estimated > 0) {
      return Duration(minutes: estimated);
    }

    if (startTime != null &&
        endTime != null &&
        startTime!.isNotEmpty &&
        endTime!.isNotEmpty) {
      final start = _parseTimeParts(startTime!);
      final end = _parseTimeParts(endTime!);
      if (start != null && end != null) {
        final startTotal = start.$1 * 60 + start.$2;
        final endTotal = end.$1 * 60 + end.$2;
        final diff = endTotal - startTotal;
        if (diff > 0) {
          return Duration(minutes: diff);
        }
      }
    }

    if (timeSlot != null && timeSlot!.displayTime.contains(' - ')) {
      final parts = timeSlot!.displayTime.split(' - ');
      if (parts.length == 2) {
        final start = _parseTimeParts(parts[0].trim());
        final end = _parseTimeParts(parts[1].trim());
        if (start != null && end != null) {
          final startTotal = start.$1 * 60 + start.$2;
          final endTotal = end.$1 * 60 + end.$2;
          final diff = endTotal - startTotal;
          if (diff > 0) {
            return Duration(minutes: diff);
          }
        }
      }
    }

    return const Duration(minutes: 30);
  }

  /// Immediate Consultation start on the stored session day (never "today").
  DateTime _consultNowDateTime() {
    final ymd = _ymdParts(date);
    final parsedTime =
        (startTime != null && startTime!.trim().isNotEmpty)
            ? _parseTimeParts(startTime!.trim())
            : null;
    final hour = parsedTime?.$1 ?? 0;
    final minute = parsedTime?.$2 ?? 0;

    if (ymd != null) {
      return DateTime(ymd.$1, ymd.$2, ymd.$3, hour, minute);
    }

    return DateTime(2000, 1, 1, hour, minute);
  }

  static (int, int, int)? _ymdParts(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw.trim());
    if (match == null) return null;
    return (
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
  }

  (int, int)? _parseTimeParts(String timeStr) {
    try {
      if (timeStr.contains('AM') || timeStr.contains('PM')) {
        final isPM = timeStr.contains('PM');
        final timeOnly = timeStr.replaceAll(RegExp(r'[APM\s]'), '');
        final hm = timeOnly.split(':');
        var hour = int.parse(hm[0]);
        final minute = hm.length > 1 ? int.parse(hm[1]) : 0;
        if (isPM && hour != 12) hour += 12;
        if (!isPM && hour == 12) hour = 0;
        return (hour, minute);
      }
      final hm = timeStr.split(':');
      return (int.parse(hm[0]), hm.length > 1 ? int.parse(hm[1]) : 0);
    } catch (_) {
      return null;
    }
  }
}

class Counselor {
  final int id;
  final String name;
  final String nickName;
  final String image;

  Counselor({
    required this.id,
    required this.name,
    this.nickName = '',
    required this.image,
  });

  /// Nickname when set; otherwise legal name.
  String get displayName {
    final nick = nickName.trim();
    if (nick.isNotEmpty) return nick;
    return name.trim();
  }

  factory Counselor.fromJson(Map<String, dynamic> json) {
    return Counselor(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      nickName: json['nick_name']?.toString() ?? '',
      image: json['image'] ?? '',
    );
  }
}

class TimeSlotInfo {
  final int id;
  final String displayTime;
  final int isActive;

  TimeSlotInfo({
    required this.id,
    required this.displayTime,
    required this.isActive,
  });

  factory TimeSlotInfo.fromJson(Map<String, dynamic> json) {
    return TimeSlotInfo(
      id: json['id'] ?? 0,
      displayTime: json['display_time'] ?? '',
      isActive: json['is_active'] ?? 0,
    );
  }
}
