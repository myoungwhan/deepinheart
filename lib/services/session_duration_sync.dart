import 'dart:convert';

import 'package:deepinheart/config/api_endpoints.dart';
import 'package:http/http.dart' as http;

/// Syncs live session elapsed time from appointment `start_time` (HH:mm:ss).
class SessionDurationSync {
  static DateTime? startDateTimeFromStartTime(
    String? startTime, [
    DateTime? now,
  ]) {
    if (startTime == null || startTime.isEmpty || startTime == 'null') {
      return null;
    }

    try {
      final parts = startTime.split(':');
      if (parts.length < 2) return null;

      final current = now ?? DateTime.now();
      return DateTime(
        current.year,
        current.month,
        current.day,
        int.parse(parts[0]),
        int.parse(parts[1]),
        parts.length > 2 ? int.parse(parts[2]) : 0,
      );
    } catch (_) {
      return null;
    }
  }

  static Duration? elapsedFromStartTime(String? startTime, [DateTime? now]) {
    final start = startDateTimeFromStartTime(startTime, now);
    if (start == null) return null;

    final current = now ?? DateTime.now();
    var elapsedSeconds = current.difference(start).inSeconds;
    if (elapsedSeconds < 0) {
      elapsedSeconds += 24 * 60 * 60;
    }

    return Duration(seconds: elapsedSeconds);
  }

  static dynamic parseAppointmentData(dynamic data, int appointmentId) {
    if (data is List) {
      for (final item in data) {
        if (item is Map && item['id'] == appointmentId) {
          return item;
        }
      }
      return null;
    }
    return data;
  }

  static Future<SessionDurationResult?> fetchFromAppointment(
    int appointmentId,
    String token,
  ) async {
    try {
      final response = await http
          .get(
            Uri.parse('${ApiEndPoints.BASE_URL}appointment/$appointmentId'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(response.body);
      if (decoded['success'] != true || decoded['data'] == null) return null;

      final appointmentData = parseAppointmentData(
        decoded['data'],
        appointmentId,
      );
      if (appointmentData == null) return null;

      final rawStartTime = appointmentData['start_time']?.toString();
      final startTime = rawStartTime != null &&
              rawStartTime.isNotEmpty &&
              rawStartTime != 'null'
          ? rawStartTime
          : null;

      return SessionDurationResult(
        startTime: startTime,
        elapsed: elapsedFromStartTime(startTime),
        startDateTime: startDateTimeFromStartTime(startTime),
        appointmentType: appointmentData['type']?.toString() ?? '',
      );
    } catch (_) {
      return null;
    }
  }
}

class SessionDurationResult {
  final String? startTime;
  final Duration? elapsed;
  final DateTime? startDateTime;
  final String appointmentType;

  const SessionDurationResult({
    required this.startTime,
    required this.elapsed,
    required this.startDateTime,
    required this.appointmentType,
  });

  bool get hasStartTime => startTime != null && startTime!.isNotEmpty;
}
