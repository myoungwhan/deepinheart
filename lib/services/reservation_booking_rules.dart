import 'package:deepinheart/Controller/Model/services_model.dart';
import 'package:deepinheart/services/time_slot_display_helper.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

/// Shared booking-window rules for user reservation and reschedule flows.
class ReservationBookingRules {
  static const List<int> allowedMinBookingMinutes = [30, 60, 120];
  static const List<int> allowedMaxBookingDays = [7, 14, 30, 90];

  static DateTime startOfDay(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static int normalizeMinBookingTime(int? value) {
    if (value != null && allowedMinBookingMinutes.contains(value)) {
      return value;
    }
    return 30;
  }

  static int normalizeMaxBookingPeriod(int? value) {
    if (value != null && allowedMaxBookingDays.contains(value)) {
      return value;
    }
    return 7;
  }

  static DateTime lastBookableDay(int maxBookingPeriodDays, [DateTime? from]) {
    final today = startOfDay(from ?? DateTime.now());
    final days = normalizeMaxBookingPeriod(maxBookingPeriodDays);
    return today.add(Duration(days: days));
  }

  static bool isDateSelectable(
    DateTime day,
    Reservation reservation,
    Holidays holidays,
  ) {
    final normalizedDay = startOfDay(day);
    final today = startOfDay(DateTime.now());

    if (normalizedDay.isBefore(today)) {
      return false;
    }

    if (normalizedDay.isAfter(
      lastBookableDay(reservation.maxBookingPeriod),
    )) {
      return false;
    }

    if (_isRegularHoliday(normalizedDay, holidays.holidayRegular)) {
      return false;
    }

    final formatted = DateFormat('dd-MM-yyyy').format(normalizedDay);
    if (holidays.holidayTemporary.contains(formatted)) {
      return false;
    }

    return true;
  }

  static bool isPastDate(DateTime day, [DateTime? now]) {
    final today = startOfDay(now ?? DateTime.now());
    return startOfDay(day).isBefore(today);
  }

  static bool isPastDateTime(
    DateTime day,
    String slotDisplayTime, [
    DateTime? now,
  ]) {
    if (isPastDate(day, now)) {
      return true;
    }

    final current = now ?? DateTime.now();
    if (!isSameDay(startOfDay(day), startOfDay(current))) {
      return false;
    }

    final minutes = timeLabelToMinutes(slotDisplayTime);
    if (minutes >= 9999) {
      return false;
    }

    final slotDateTime = DateTime(
      day.year,
      day.month,
      day.day,
      minutes ~/ 60,
      minutes % 60,
    );

    return !slotDateTime.isAfter(current);
  }

  static bool isSlotSelectable(
    DateTime day,
    String displayTime,
    int minBookingMinutes,
  ) {
    if (!isSameDay(startOfDay(day), startOfDay(DateTime.now()))) {
      return true;
    }

    final minutes = timeLabelToMinutes(displayTime);
    if (minutes >= 9999) {
      return true;
    }

    final slotDateTime = DateTime(
      day.year,
      day.month,
      day.day,
      minutes ~/ 60,
      minutes % 60,
    );

    return slotDateTime.isAfter(
      DateTime.now().add(Duration(minutes: minBookingMinutes)),
    );
  }

  static bool _isRegularHoliday(DateTime day, List<String> regularHolidays) {
    if (regularHolidays.isEmpty) return false;

    const weekdayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final label = weekdayLabels[day.weekday - 1];
    final short = label.toLowerCase(); // mon

    for (final raw in regularHolidays) {
      final value = raw.trim();
      if (value.isEmpty) continue;
      if (value == label || value.toLowerCase() == short) return true;
      // Numeric day_of_week (0=Sun..6=Sat or 1=Mon..7=Sun).
      final asInt = int.tryParse(value);
      if (asInt != null) {
        if (asInt == day.weekday) return true; // 1=Mon .. 7=Sun
        if (asInt == day.weekday % 7) return true; // 0=Sun .. 6=Sat
      }
    }
    return false;
  }
}
