/// Resolves the Firestore/Agora call channel for an appointment.
///
/// Prefers API `chanel_id`. Fallback is type-aware so scheduled bookings never
/// accidentally use `consultnow_{id}` (and vice versa).
String resolveCallChannelName({
  required String chanelId,
  required int appointmentId,
  required String type,
}) {
  final trimmed = chanelId.trim();
  if (trimmed.isNotEmpty) return trimmed;

  final isAppointment = type.toLowerCase() == 'appointment';
  return isAppointment
      ? 'appointment_$appointmentId'
      : 'consultnow_$appointmentId';
}
