import 'package:get/get.dart';
import 'package:intl/intl.dart';

/// Korean Standard Time helpers (fixed UTC+9, no DST).
///
/// Appointments and admin-facing times are treated as KST wall-clock values
/// regardless of the device timezone.
abstract final class KstDateTimeService {
  static const Duration kstOffset = Duration(hours: 9);

  /// Current KST wall-clock components (year/month/day/hour match Korea).
  static DateTime nowKst() => DateTime.now().toUtc().add(kstOffset);

  /// UTC instant for countdown / comparison logic.
  static DateTime nowUtc() => DateTime.now().toUtc();

  /// KST calendar date only (midnight KST as wall-clock components).
  static DateTime kstDateOnly(int year, int month, int day) {
    return DateTime(year, month, day);
  }

  /// Appointment start in KST wall-clock (safe for [DateFormat] display).
  static DateTime appointmentKst(String ymd, int hour, int minute) {
    final parts = ymd.split('-');
    if (parts.length != 3) {
      throw FormatException('Invalid date: $ymd');
    }
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
      hour,
      minute,
    );
  }

  /// Appointment start as UTC instant (for diffs vs [nowUtc]).
  static DateTime appointmentInstantUtc(String ymd, int hour, int minute) {
    final parts = ymd.split('-');
    if (parts.length != 3) {
      throw FormatException('Invalid date: $ymd');
    }
    return DateTime.utc(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
      hour,
      minute,
    ).subtract(kstOffset);
  }

  /// Duration until a KST wall-clock [DateTime] (negative = past).
  static Duration remainingUntilKst(DateTime kst) {
    return DateTime.utc(
      kst.year,
      kst.month,
      kst.day,
      kst.hour,
      kst.minute,
      kst.second,
    ).subtract(kstOffset).difference(nowUtc());
  }

  /// Whether [nowUtc] is after join window (default 5 min before start).
  static bool isJoinable(
    String ymd,
    int hour,
    int minute, {
    int minutesBefore = 5,
  }) {
    final startUtc = appointmentInstantUtc(ymd, hour, minute);
    final joinUtc = startUtc.subtract(Duration(minutes: minutesBefore));
    return nowUtc().isAfter(joinUtc);
  }

  /// Whether two datetimes fall on the same KST calendar day.
  static bool isSameKstDay(DateTime a, DateTime b) {
    final ak = _asKstWallClock(a);
    final bk = _asKstWallClock(b);
    return ak.year == bk.year && ak.month == bk.month && ak.day == bk.day;
  }

  /// Parse API / backend datetime strings into KST wall-clock [DateTime].
  static DateTime parseApiDateTime(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return DateTime.fromMillisecondsSinceEpoch(0);
    }

    if (trimmed.contains('T')) {
      final utc = DateTime.parse(trimmed).toUtc();
      return utc.add(kstOffset);
    }

    final korean = tryParseKoreanDate(trimmed);
    if (korean != null) return korean;

    // Naive "Y-m-d H:i:s" from Laravel (KST after backend config).
    final spaceIdx = trimmed.indexOf(' ');
    if (spaceIdx > 0) {
      final datePart = trimmed.substring(0, spaceIdx);
      final timePart = trimmed.substring(spaceIdx + 1);
      final dateParts = datePart.split('-');
      if (dateParts.length == 3) {
        final timeSegments = timePart.split(':');
        if (timeSegments.length >= 2) {
          return DateTime(
            int.parse(dateParts[0]),
            int.parse(dateParts[1]),
            int.parse(dateParts[2]),
            int.parse(timeSegments[0]),
            int.parse(timeSegments[1]),
            timeSegments.length > 2 ? int.parse(timeSegments[2]) : 0,
          );
        }
      }
    }

    // Date-only "Y-m-d"
    final dateOnly = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
    final dateMatch = dateOnly.firstMatch(trimmed);
    if (dateMatch != null) {
      return DateTime(
        int.parse(dateMatch.group(1)!),
        int.parse(dateMatch.group(2)!),
        int.parse(dateMatch.group(3)!),
      );
    }

    // Pre-formatted coin history: "28 May 2026, 01:15 AM"
    const pattern = 'dd MMM yyyy, hh:mm a';
    for (final loc in ['en_US', 'ko_KR', Get.locale?.toString() ?? '']) {
      if (loc.isEmpty) continue;
      try {
        return DateFormat(pattern, loc).parse(trimmed);
      } catch (_) {}
    }

    return DateTime.parse(trimmed).toUtc().add(kstOffset);
  }

  /// Best-effort parse; returns null on failure.
  static DateTime? tryParseApiDateTime(String raw) {
    try {
      final result = parseApiDateTime(raw);
      if (result.millisecondsSinceEpoch <= 0) return null;
      return result;
    } catch (_) {
      return null;
    }
  }

  static String formatDateTime(
    DateTime kst, {
    bool? koreanLocale,
  }) {
    final isKo = koreanLocale ?? Get.locale?.languageCode == 'ko';
    if (isKo) {
      return DateFormat('yyyy년 M월 d일, a h:mm', 'ko_KR').format(kst);
    }
    return DateFormat('dd MMM yyyy, hh:mm a', 'en_US').format(kst);
  }

  /// Parse "10:00 AM" / "14:30" into 24h hour and minute.
  static (int hour, int minute)? parseTimeString(String timeStr) {
    try {
      final trimmed = timeStr.trim();
      if (trimmed.contains('AM') || trimmed.contains('PM')) {
        final isPM = trimmed.contains('PM');
        final timeOnly = trimmed.replaceAll(RegExp(r'[APM\s]'), '');
        final hm = timeOnly.split(':');
        var hour = int.parse(hm[0]);
        final minute = hm.length > 1 ? int.parse(hm[1]) : 0;
        if (isPM && hour != 12) hour += 12;
        if (!isPM && hour == 12) hour = 0;
        return (hour, minute);
      }

      final hm = trimmed.split(':');
      return (
        int.parse(hm[0]),
        hm.length > 1 ? int.parse(hm[1]) : 0,
      );
    } catch (_) {
      return null;
    }
  }

  /// Build appointment instant from date + slot display string ("10:00 AM - 11:00 AM").
  static DateTime? appointmentInstantFromSlot(String ymd, String displayTime) {
    final startStr = displayTime.split(' - ').first.trim();
    final parsed = parseTimeString(startStr);
    if (parsed == null) return null;
    return appointmentInstantUtc(ymd, parsed.$1, parsed.$2);
  }

  static DateTime? appointmentKstFromSlot(String ymd, String displayTime) {
    final startStr = displayTime.split(' - ').first.trim();
    final parsed = parseTimeString(startStr);
    if (parsed == null) return null;
    return appointmentKst(ymd, parsed.$1, parsed.$2);
  }

  /// KST wall-clock components → UTC instant.
  static DateTime kstToUtcInstant(DateTime kst) {
    return DateTime.utc(
      kst.year,
      kst.month,
      kst.day,
      kst.hour,
      kst.minute,
      kst.second,
    ).subtract(kstOffset);
  }

  static DateTime _asKstWallClock(DateTime dt) {
    if (dt.isUtc) return dt.add(kstOffset);
    return dt;
  }

  static DateTime? tryParseKoreanDate(String input) {
    final s = input.trim();

    final re1 = RegExp(
      r'^(\d{4})\s*년\s*(\d{1,2})\s*월\s*(\d{1,2})\s*일.*?(오전|오후)\s*(\d{1,2})\s*시\s*(\d{1,2})\s*분',
    );
    final m1 = re1.firstMatch(s);
    if (m1 != null) {
      final year = int.parse(m1.group(1)!);
      final month = int.parse(m1.group(2)!);
      final day = int.parse(m1.group(3)!);
      final ampm = m1.group(4)!;
      var hour = int.parse(m1.group(5)!);
      final minute = int.parse(m1.group(6)!);

      final isPm = ampm.contains('오후');
      if (isPm && hour < 12) hour += 12;
      if (!isPm && hour == 12) hour = 0;

      return DateTime(year, month, day, hour, minute);
    }

    final re2 = RegExp(
      r'^(\d{1,2})\s+(\d{1,2})\s*월\s*(\d{4}),\s*(\d{1,2}):(\d{2})\s*([aApP][mM])',
    );
    final m2 = re2.firstMatch(s);
    if (m2 != null) {
      final day = int.parse(m2.group(1)!);
      final month = int.parse(m2.group(2)!);
      final year = int.parse(m2.group(3)!);
      var hour = int.parse(m2.group(4)!);
      final minute = int.parse(m2.group(5)!);
      final ampm = m2.group(6)!.toLowerCase();

      final isPm = ampm == 'pm';
      if (isPm && hour < 12) hour += 12;
      if (!isPm && hour == 12) hour = 0;

      return DateTime(year, month, day, hour, minute);
    }

    return null;
  }
}
