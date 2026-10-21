import 'package:deepinheart/Controller/Model/availability_model.dart';
import 'package:deepinheart/Controller/Model/reservation_model.dart';
import 'package:deepinheart/Controller/Model/services_model.dart' as service_models;
import 'package:deepinheart/Controller/Model/time_slot_model.dart';
import 'package:deepinheart/Controller/Viewmodel/api_client.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/main.dart';
import 'package:deepinheart/services/kst_date_time_service.dart';
import 'package:deepinheart/services/reservation_booking_rules.dart';
import 'package:deepinheart/services/time_slot_display_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

class BookingViewmodel extends ChangeNotifier {
  UserViewModel get userViewModel {
    final context = navigatorKey.currentContext;
    if (context == null) {
      throw StateError('Navigator context is not ready for BookingViewmodel');
    }
    return context.read<UserViewModel>();
  }

  List<TimeSlot> slots = [
    TimeSlot('13:00'),
    TimeSlot('13:30', available: false),
    TimeSlot('14:00'),
    TimeSlot('14:30'),
    TimeSlot('15:00'),
    TimeSlot('15:30', available: false),
    TimeSlot('16:00'),
    TimeSlot('16:30'),
    TimeSlot('17:00'),
    TimeSlot('17:30'),
    TimeSlot('18:00'),
    TimeSlot('18:30'),
    TimeSlot('19:00'),
    TimeSlot('19:30'),
    TimeSlot('20:00', available: false),
  ];

  ApiClient apiClient = ApiClient();
  bool isLoadingSlots = false;
  bool isLoadingReservations = false;
  service_models.Reservation? lastAvailabilityReservation;

  // Real reservation data from API
  List<ReservationGroup> _upcomingReservations = [];
  List<ReservationGroup> pastReservations = [];

  void _safeNotify() {
    // Avoid "setState during build" when callers forget to defer.
    final phase = WidgetsBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      notifyListeners();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifyListeners();
      });
    }
  }

  // Fetch availability from API
  Future<void> fetchAvailability({
    required int sectionId,
    required String date,
    required int counselorId,
    service_models.Reservation? fallbackReservation,
    service_models.Holidays? holidays,
  }) async {
    try {
      isLoadingSlots = true;
      _safeNotify();

      final url =
          '${ApiEndPoints.BASE_URL}appointment-availability?section_id=$sectionId&date=$date&counselor_id=$counselorId';

      final response = await apiClient.request(url: url, method: 'GET');

      if (response != null) {
        final availabilityResponse = AvailabilityResponse.fromJson(response);

        if (availabilityResponse.success && availabilityResponse.data != null) {
          final data = availabilityResponse.data!;
          lastAvailabilityReservation =
              data.reservation ?? fallbackReservation;

          final minBookingMinutes =
              lastAvailabilityReservation?.minBookingTime ?? 30;
          final selectedDate = DateTime.tryParse(date) ?? DateTime.now();

          // Update slots based on API response
          slots.clear();

          for (var dayAvailability in data.availability) {
            for (var slotItem in dayAvailability.slots) {
              final isAvailable = slotItem.isAvailable &&
                  ReservationBookingRules.isSlotSelectable(
                    selectedDate,
                    slotItem.slot.displayTime,
                    minBookingMinutes,
                  );
              slots.add(
                TimeSlot(
                  slotItem.slot.displayTime,
                  id: slotItem.slot.id,
                  available: isAvailable,
                ),
              );
            }
          }
          slots = sortByDisplayTime(slots, (slot) => slot.label);
        } else {
          // No availability found, clear slots
          slots.clear();
          lastAvailabilityReservation = fallbackReservation;
        }
      }
    } catch (e) {
      debugPrint('Error fetching availability: $e');
      // Outside booking window / holiday / network — show empty slots.
      slots.clear();
      lastAvailabilityReservation = fallbackReservation;
    } finally {
      isLoadingSlots = false;
      _safeNotify();
    }
  }

  // Store appointment
  Future<Map<String, dynamic>?> storeAppointment(
    Map<String, dynamic> requestData,
  ) async {
    try {
      final url = '${ApiEndPoints.BASE_URL}appointment-store';

      final response = await apiClient.request(
        url: url,
        method: 'POST',
        body: requestData,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${userViewModel.userModel!.data.token}',
        },
      );

      print(requestData.toString());
      if (response != null) {
        return response;
      }

      return {'success': false, 'message': 'Failed to store appointment'};
    } catch (e) {
      debugPrint('Error storing appointment: $e');
      return {'success': false, 'message': 'Error: $e'};
    }
  }

  // Fetch reservations from API
  Future<void> fetchReservations({required String status}) async {
    try {
      isLoadingReservations = true;
      notifyListeners();

      final url = '${ApiEndPoints.BASE_URL}reservation?status=$status';

      final response = await apiClient.request(
        url: url,
        method: 'GET',
        headers: {
          'Authorization': 'Bearer ${userViewModel.userModel!.data.token}',
        },
      );

      if (response != null && response['success'] == true) {
        List<dynamic> data = response['data'] ?? [];

        if (status == 'upcoming') {
          _upcomingReservations =
              data.map((group) => ReservationGroup.fromJson(group)).toList();
          print('🔍 Upcoming reservations: ${_upcomingReservations.length}');
        } else if (status == 'past') {
          // Past reservations come as flat list of appointments
          // Parse and group them by date
          pastReservations = _parsePastReservations(data);
        }
      } else {
        // Handle error case
        if (status == 'upcoming') {
          _upcomingReservations = [];
        } else if (status == 'past') {
          pastReservations = [];
        }
      }
    } catch (e) {
      debugPrint('Error fetching reservations: $e');
      // Keep existing data on error
    } finally {
      isLoadingReservations = false;
      notifyListeners();
    }
  }

  /// Parse past reservations from flat list and group by date
  List<ReservationGroup> _parsePastReservations(List<dynamic> data) {
    // Parse appointments
    List<Appointment> appointments =
        data.map((item) => Appointment.fromJson(item)).toList();

    // Hide never-started canceled consult_now duplicates left from older sibling
    // cleanup (superseded by a confirmed session for the same counselor).
    appointments = _excludeSupersededConsultNowCancels(appointments);

    // Newest sessions first (date → end_time → start_time → id).
    appointments.sort(_comparePastAppointmentsNewestFirst);

    // Group by date while preserving newest-first order within each day.
    final groupedByDate = <String, List<Appointment>>{};
    for (final appointment in appointments) {
      final dateKey = appointment.date ?? 'Unknown Date';
      groupedByDate.putIfAbsent(dateKey, () => []).add(appointment);
    }

    return groupedByDate.entries
        .map(
          (e) => ReservationGroup(
            title: _formatDateTitle(e.key),
            appointments: e.value,
          ),
        )
        .toList();
  }

  /// Newest first: date, then end_time, then start_time, then id.
  int _comparePastAppointmentsNewestFirst(Appointment a, Appointment b) {
    final dateCmp = (b.date ?? '').compareTo(a.date ?? '');
    if (dateCmp != 0) return dateCmp;

    final endCmp = _compareTimeDesc(a.endTime, b.endTime);
    if (endCmp != 0) return endCmp;

    final startCmp = _compareTimeDesc(a.startTime, b.startTime);
    if (startCmp != 0) return startCmp;

    return b.id.compareTo(a.id);
  }

  /// Descending time compare; null/empty times sort after real times.
  int _compareTimeDesc(String? a, String? b) {
    final aVal = a?.trim() ?? '';
    final bVal = b?.trim() ?? '';
    final aEmpty = aVal.isEmpty;
    final bEmpty = bVal.isEmpty;
    if (aEmpty && bEmpty) return 0;
    if (aEmpty) return 1;
    if (bEmpty) return -1;
    return bVal.compareTo(aVal);
  }

  /// Drop canceled consult_now rows that never started when the same counselor
  /// already has a confirmed consult_now (legacy sibling-cancel spam).
  List<Appointment> _excludeSupersededConsultNowCancels(
    List<Appointment> appointments,
  ) {
    final confirmedCounselorIds = <int>{};
    for (final apt in appointments) {
      if (!apt.isConsultNow) continue;
      if (!apt.isConfirmed) continue;
      confirmedCounselorIds.add(apt.counselor.id);
    }
    if (confirmedCounselorIds.isEmpty) return appointments;

    return appointments.where((apt) {
      if (!apt.isConsultNow) return true;
      final status = apt.status.toLowerCase();
      if (status != 'canceled' && status != 'cancelled') return true;
      final started = apt.startTime != null && apt.startTime!.trim().isNotEmpty;
      if (started) return true;
      if (!confirmedCounselorIds.contains(apt.counselor.id)) return true;
      return false;
    }).toList();
  }

  /// Format date string to readable title
  String _formatDateTitle(String date) {
    try {
      final dateParts = date.split('-');
      if (dateParts.length == 3) {
        final year = int.parse(dateParts[0]);
        final month = int.parse(dateParts[1]);
        final day = int.parse(dateParts[2]);
        final dateTime = KstDateTimeService.kstDateOnly(year, month, day);
        final now = KstDateTimeService.nowKst();
        final today = KstDateTimeService.kstDateOnly(now.year, now.month, now.day);
        final yesterday = today.subtract(const Duration(days: 1));

        if (KstDateTimeService.isSameKstDay(dateTime, today)) {
          return 'Today';
        } else if (KstDateTimeService.isSameKstDay(dateTime, yesterday)) {
          return 'Yesterday';
        } else {
          const months = [
            'January',
            'February',
            'March',
            'April',
            'May',
            'June',
            'July',
            'August',
            'September',
            'October',
            'November',
            'December',
          ];
          return '${months[month - 1]} $day, $year';
        }
      }
    } catch (e) {
      debugPrint('Error parsing date: $e');
    }
    return date;
  }

  /// Cancel appointment
  Future<Map<String, dynamic>> cancelAppointment(int appointmentId) async {
    try {
      final url =
          '${ApiEndPoints.BASE_URL}appointment-cancel?appointment_id=$appointmentId';

      final response = await apiClient.request(
        url: url,
        method: 'GET',
        headers: {
          'Authorization': 'Bearer ${userViewModel.userModel!.data.token}',
        },
      );

      if (response != null && response['success'] == true) {
        debugPrint('Appointment cancelled successfully: $response');
        return response;
      } else {
        debugPrint('Failed to cancel appointment: $response');
        return {
          'success': false,
          'message': response?['message'] ?? 'Failed to cancel appointment',
        };
      }
    } catch (e) {
      debugPrint('Error cancelling appointment: $e');
      return {'success': false, 'message': 'Failed to connect to server: $e'};
    }
  }

  // Helper to check if an appointment should be considered as "past/completed"
  bool _isAppointmentCompleted(Appointment appointment) {
    // Explicitly completed
    if (appointment.isCompleted) return true;

    // For scheduled appointments: confirmed + accepted + date has passed
    if (appointment.isAppointment) {
      if (appointment.isConfirmed && appointment.isAccepted) {
        // Check if appointment date and time has passed
        if (appointment.date != null && appointment.timeSlot != null) {
          try {
            final dateParts = appointment.date!.split('-');
            if (dateParts.length == 3) {
              // Parse time from displayTime
              final displayTime = appointment.timeSlot!.displayTime;
              final timeParts = displayTime.split(' - ');
              if (timeParts.isNotEmpty) {
                final endTimeStr =
                    timeParts.length > 1
                        ? timeParts[1].trim()
                        : timeParts[0].trim();

                final endParsed = KstDateTimeService.parseTimeString(endTimeStr);
                if (endParsed == null) return false;

                final endUtc = KstDateTimeService.appointmentInstantUtc(
                  appointment.date!,
                  endParsed.$1,
                  endParsed.$2,
                );

                if (KstDateTimeService.nowUtc().isAfter(endUtc)) {
                  return true;
                }
              }
            }
          } catch (e) {
            debugPrint('Error parsing appointment date: $e');
          }
        }
      }
    }

    // For consult_now: confirmed + accepted = completed (since it's immediate)
    if (appointment.isConsultNow) {
      if ((appointment.isConfirmed ||
              appointment.status.toLowerCase() == 'confirmed') &&
          appointment.isAccepted) {
        return true;
      }
    }

    return false;
  }

  // Getters for reservation data with proper filtering
  List<ReservationGroup> get upcomingReservations {
    List<ReservationGroup> filteredGroups = [];

    for (var group in _upcomingReservations) {
      List<Appointment> upcomingAppointments = [];

      for (var appointment in group.appointments) {
        // Only include if NOT completed
        // if (!_isAppointmentCompleted(appointment)) {
        upcomingAppointments.add(appointment);
        // }
      }

      if (upcomingAppointments.isNotEmpty) {
        filteredGroups.add(
          ReservationGroup(
            title: group.title,
            appointments: upcomingAppointments,
          ),
        );
      }
    }

    return filteredGroups;
  }

  // Legacy getters for compatibility with existing UI
  List<Reservation> get upcoming {
    List<Reservation> allUpcoming = [];
    for (var group in upcomingReservations) {
      for (var appointment in group.appointments) {
        allUpcoming.add(appointment.toLegacyReservation());
      }
    }
    return allUpcoming;
  }

  List<Reservation> get past {
    List<Reservation> allPast = [];
    for (var group in pastReservations) {
      for (var appointment in group.appointments) {
        allPast.add(appointment.toLegacyReservation());
      }
    }
    return allPast;
  }

  // Legacy getter for all reservations (combines upcoming and past)
  List<Reservation> get all {
    List<Reservation> allReservations = [];
    allReservations.addAll(upcoming);
    allReservations.addAll(past);
    return allReservations;
  }
}
