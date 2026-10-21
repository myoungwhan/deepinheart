import 'package:deepinheart/Controller/Model/time_slot_model.dart';
import 'package:deepinheart/Controller/Model/time_slots_model.dart';

/// Morning band: 00:00–11:30. Afternoon band: 12:00–23:30.
const String kMorningPeriodKey = 'Morning';
const String kAfternoonPeriodKey = 'Afternoon';

/// Parse "HH:mm" to minutes since midnight; unknown values sort last.
int timeLabelToMinutes(String displayTime) {
  final parts = displayTime.trim().split(':');
  if (parts.length < 2) {
    return 9999;
  }

  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) {
    return 9999;
  }

  return hour * 60 + minute;
}

List<T> sortByDisplayTime<T>(
  List<T> items,
  String Function(T item) getLabel,
) {
  final sorted = List<T>.from(items);
  sorted.sort(
    (a, b) => timeLabelToMinutes(getLabel(a))
        .compareTo(timeLabelToMinutes(getLabel(b))),
  );
  return sorted;
}

/// Group booking [TimeSlot]s into morning / afternoon, sorted chronologically.
Map<String, List<TimeSlot>> groupBookingSlotsByPeriod(List<TimeSlot> slots) {
  final grouped = <String, List<TimeSlot>>{
    kMorningPeriodKey: [],
    kAfternoonPeriodKey: [],
  };

  for (final slot in slots) {
    final minutes = timeLabelToMinutes(slot.label);
    if (minutes < 12 * 60) {
      grouped[kMorningPeriodKey]!.add(slot);
    } else {
      grouped[kAfternoonPeriodKey]!.add(slot);
    }
  }

  grouped[kMorningPeriodKey] =
      sortByDisplayTime(grouped[kMorningPeriodKey]!, (s) => s.label);
  grouped[kAfternoonPeriodKey] =
      sortByDisplayTime(grouped[kAfternoonPeriodKey]!, (s) => s.label);

  return grouped;
}

List<Slot> sortCounselorSlots(List<Slot> slots) {
  return sortByDisplayTime(slots, (slot) => slot.displayTime);
}

/// Morning period groups first, then afternoon, then any other period.
int counselorPeriodSortOrder(String period) {
  switch (period.toLowerCase()) {
    case 'morning':
      return 0;
    case 'afternoon':
      return 1;
    default:
      return 2;
  }
}

List<TimeSlotData> sortCounselorPeriodGroups(List<TimeSlotData> groups) {
  final sorted = List<TimeSlotData>.from(groups);
  sorted.sort(
    (a, b) => counselorPeriodSortOrder(
      a.period,
    ).compareTo(counselorPeriodSortOrder(b.period)),
  );
  return sorted;
}

List<String> sortDisplayTimeLabels(List<String> labels) {
  return sortByDisplayTime(labels, (label) => label);
}
