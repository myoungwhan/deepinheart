import 'dart:async';
import 'dart:convert';

import 'package:deepinheart/Controller/Model/time_slot_model.dart';
import 'package:deepinheart/Controller/Viewmodel/booking_viewmodel.dart';
import 'package:deepinheart/Controller/Viewmodel/counselor_appointment_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/service_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:deepinheart/config/string_constants.dart';
import 'package:deepinheart/screens/calls/chat_history_screen.dart';
import 'package:deepinheart/services/time_slot_display_helper.dart';
import 'package:deepinheart/screens_consoler/models/appointment_model.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/appointment_details_dialog.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/client_details_dialog.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_accept_booking_dialog.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_appointment_ui_helpers.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_delete_reservation_dialog.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_pending_booking_screen.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_reject_booking_dialog.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/counselor_reservation_details_screen.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/screens/home/widget/sub_category_chip.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/consultation_tab_bar.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/rating_view.dart';
import 'package:deepinheart/views/text_styles.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';

class ConsultaionCardview extends StatefulWidget {
  final ConsultationTab type;
  final AppointmentData appointment;

  /// When set (reservation list, deduped consult_now row), total open consult_now
  /// requests for this client; shown as `Name(count)` (e.g. user1(3)).
  final int? consultNowRequestCount;

  const ConsultaionCardview({
    Key? key,
    required this.type,
    required this.appointment,
    this.consultNowRequestCount,
  }) : super(key: key);

  @override
  State<ConsultaionCardview> createState() => _ConsultaionCardviewState();
}

class _ConsultaionCardviewState extends State<ConsultaionCardview>
    with SingleTickerProviderStateMixin {
  Timer? _updateTimer;
  String _remainingTime = "";
  Color _remainingTimeColor = Colors.grey;
  late AnimationController _blinkController;
  bool _hasPlayedSound = false;

  @override
  void initState() {
    super.initState();
    // Initialize blink animation controller
    _blinkController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 500), // Blink every 500ms
    );

    // Start blinking if this is a consult_now request
    if (_isConsultNowRequest(widget.appointment)) {
      _blinkController.repeat(reverse: true);
    }

    _updateRemainingTime();

    // Check if this is a consult_now request and play sound
    _checkAndPlaySound();

    // Update every 15 seconds for real-time feel
    _updateTimer = Timer.periodic(Duration(seconds: 15), (timer) {
      if (mounted) {
        _updateRemainingTime();
        // Also refresh appointments silently in the background
        _refreshAppointmentsSilently();
        // Check for new consult_now requests
        _checkAndPlaySound();
      }
    });
  }

  @override
  void didUpdateWidget(covariant ConsultaionCardview oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldApt = oldWidget.appointment;
    final newApt = widget.appointment;
    final countChanged =
        oldWidget.consultNowRequestCount != widget.consultNowRequestCount;
    if (oldApt.id != newApt.id ||
        oldApt.counselorStatus != newApt.counselorStatus ||
        oldApt.status != newApt.status ||
        countChanged) {
      if (oldApt.id != newApt.id ||
          oldApt.counselorStatus != newApt.counselorStatus ||
          oldApt.status != newApt.status) {
        _hasPlayedSound = false;
      }
      _updateRemainingTime();
      _checkAndPlaySound();
      if (_isConsultNowRequest(newApt)) {
        if (!_blinkController.isAnimating) {
          _blinkController.repeat(reverse: true);
        }
      } else if (_blinkController.isAnimating) {
        _blinkController.stop();
      }
    }
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    _blinkController.dispose();
    super.dispose();
  }

  // Check if this is a consult_now request and play sound
  void _checkAndPlaySound() {
    final isConsultNowRequest =
        appointment.type.toLowerCase() == 'consult_now' &&
        appointment.statusText.toLowerCase() == 'pending' &&
        appointment.counselorStatus.toLowerCase() == 'pending';

    if (isConsultNowRequest) {
      // Play sound if we haven't played it yet for this request
      // The sound will play once when the request first appears
      if (!_hasPlayedSound) {
        _playNotificationSound();
        _hasPlayedSound = true;
      }
    } else {
      // Reset sound flag if status changes (so it can play again for new requests)
      _hasPlayedSound = false;
    }
  }

  void _updateRemainingTime() {
    setState(() {
      _remainingTime = _getRemainingTime();
      _remainingTimeColor = _getRemainingTimeColor();
    });
  }

  void _refreshAppointmentsSilently() {
    // Refresh appointments without showing loading indicator
    if (mounted) {
      context.read<CounselorAppointmentProvider>().fetchAppointmentsSilently(
        context,
      );
    }
  }

  AppointmentData get appointment => widget.appointment;
  ConsultationTab get type => widget.type;

  String _clientNameLabel(AppointmentData currentAppointment) {
    final user = currentAppointment.user ?? appointment.user;
    final base =
        (user != null && user.displayName.isNotEmpty)
            ? user.displayName
            : 'Client';
    final n = widget.consultNowRequestCount;
    if (n != null && n >= 1 && currentAppointment.isConsultNow) {
      return '$base($n)';
    }
    return base;
  }

  // Start video/voice call based on appointment method (Agora vs WebRTC from settings)
  Future<void> _startCall(
    BuildContext context, [
    AppointmentData? forAppointment,
  ]) async {
    final apt = forAppointment ?? appointment;

    // Consult Now: Join only after Accept (prevents unbilled calls).
    if (apt.isConsultNow && !apt.isAccepted) {
      UIHelper.showMySnak(
        context: context,
        message: 'Please accept the consultation first'.tr,
        isError: true,
      );
      if (apt.isPending) {
        await showCounselorAcceptBookingDialog(
          context: context,
          appointment: apt,
          onAccepted: () {},
          estimatedDurationMinutes:
              CounselorAppointmentUiHelpers.durationMinutes(apt) ?? 30,
        );
      }
      return;
    }

    if (!CounselorAppointmentUiHelpers.canCounselorJoin(apt)) {
      UIHelper.showMySnak(
        context: context,
        message: 'Please accept the consultation first'.tr,
        isError: true,
      );
      return;
    }

    _playNotificationSound();
    await CounselorAppointmentUiHelpers.startConsultNowSession(context, apt);
    _refreshAppointmentsSilently();
  }

  // Play notification sound
  void _playNotificationSound() {
    try {
      // Play system notification sound
      SystemSound.play(SystemSoundType.alert);
    } catch (e) {
      debugPrint('Error playing sound: $e');
    }
  }

  // Get color based on appointment status
  Color _getStatusColor() {
    if (appointment.isPending) {
      return Colors.orange; // Yellow/Orange for pending
    } else if (appointment.isCompleted || appointment.isAccepted) {
      return greenColor; // Green for confirmed or completed
    } else if (appointment.isDeclined) {
      return Colors.red; // Red for declined
    } else if (appointment.isInProgress) {
      return primaryColorConsulor; // Blue for in progress
    }
    return Colors.grey; // Default
  }

  // Format display time to fix invalid formats like "24:00" to "00:00"
  String _formatDisplayTime(String displayTime) {
    try {
      // Check if it's a time range (e.g., "10:00 - 11:00" or "24:00 - 01:00")
      if (displayTime.contains(' - ')) {
        final parts = displayTime.split(' - ');
        if (parts.length == 2) {
          final startTime = _formatSingleTime(parts[0].trim());
          final endTime = _formatSingleTime(parts[1].trim());
          return '$startTime - $endTime';
        }
      }

      // Single time format
      return _formatSingleTime(displayTime);
    } catch (e) {
      // If formatting fails, return original
      return displayTime;
    }
  }

  // Format a single time string to 12-hour format with AM/PM (e.g., "24:00" -> "12:00 AM", "20:00" -> "8:00 PM")
  String _formatSingleTime(String time) {
    try {
      // Check if already in 12-hour format with AM/PM
      final hasAM = time.toUpperCase().contains('AM');
      final hasPM = time.toUpperCase().contains('PM');

      if (hasAM || hasPM) {
        // Already in 12-hour format, just clean it up
        String timeOnly = time.replaceAll(RegExp(r'[APM\s]'), '').trim();
        final parts = timeOnly.split(':');
        if (parts.length >= 2) {
          int hour = int.parse(parts[0]);
          final minute = parts[1];

          // Ensure hour is valid (0-12)
          if (hour > 12) hour = hour % 12;
          if (hour == 0) hour = 12;

          final period = hasPM ? 'PM' : 'AM';
          return '$hour:$minute $period';
        }
        return time;
      }

      // Convert from 24-hour format to 12-hour format
      String timeOnly = time.replaceAll(RegExp(r'[APM\s]'), '').trim();
      final parts = timeOnly.split(':');
      if (parts.length >= 2) {
        int hour = int.parse(parts[0]);
        final minute = parts[1];

        // Fix invalid hour "24" to "00"
        if (hour == 24) {
          hour = 0;
        } else if (hour > 23) {
          hour = hour % 24;
        }

        // Convert to 12-hour format
        String period = 'AM';
        int displayHour = hour;

        if (hour == 0) {
          displayHour = 12; // Midnight (00:00) -> 12:00 AM
        } else if (hour == 12) {
          period = 'PM'; // Noon (12:00) -> 12:00 PM
        } else if (hour > 12) {
          displayHour =
              hour -
              12; // Afternoon/Evening (13:00-23:59) -> 1:00 PM - 11:59 PM
          period = 'PM';
        } else {
          // Morning (01:00-11:59) -> 1:00 AM - 11:59 AM
          period = 'AM';
        }

        // Format as H:mm AM/PM (no leading zero for hour in 12-hour format)
        return '$displayHour:$minute $period';
      }

      return time;
    } catch (e) {
      return time;
    }
  }

  // Get remaining time until appointment (KST — matches user reservations).
  String _getRemainingTime() {
    return CounselorAppointmentUiHelpers.timeUntilReservationLabel(appointment);
  }

  // Get color for remaining time (KST-based).
  Color _getRemainingTimeColor() {
    return CounselorAppointmentUiHelpers.remainingTimeColor(
      appointment,
      fallback: _getStatusColor(),
    );
  }

  void _onDeleteReservation(
    BuildContext context,
    AppointmentData currentAppointment,
  ) {
    showCounselorDeleteReservationDialog(
      context: context,
      appointmentId: currentAppointment.id,
    );
  }

  Widget _buildDeleteChip(
    BuildContext context,
    AppointmentData currentAppointment,
  ) {
    if (type != ConsultationTab.reservation ||
        !CounselorAppointmentUiHelpers.canDeleteReservation(
          currentAppointment,
        )) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: EdgeInsets.only(top: 8.h),
      child: GestureDetector(
        onTap: () => _onDeleteReservation(context, currentAppointment),
        child: SubCategoryChipCategory(
          text: 'Delete'.tr,
          color: Colors.red.shade50,
          textColor: Colors.red,
          borderColor: Colors.red.shade200,
          fontSize: FontConstants.font_10,
          shrinkWrap: true,
        ),
      ),
    );
  }

  /// Pending → Accept/Decline only. Accepted+ready → Join only. Never both.
  Widget _buildReservationActionColumn(
    BuildContext context,
    AppointmentData currentAppointment,
  ) {
    final canJoin = CounselorAppointmentUiHelpers.canCounselorJoin(
      currentAppointment,
    );

    if (currentAppointment.isPending) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildRequestingStatusChip(currentAppointment),
          Padding(
            padding: EdgeInsets.only(top: 8.h),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: () {
                    if (currentAppointment.isAppointment) {
                      Get.to(
                        () => CounselorPendingBookingScreen(
                          appointment: currentAppointment,
                        ),
                      );
                      return;
                    }
                    showCounselorAcceptBookingDialog(
                      context: context,
                      appointment: currentAppointment,
                      onAccepted: () {},
                      estimatedDurationMinutes:
                          CounselorAppointmentUiHelpers.durationMinutes(
                            currentAppointment,
                          ) ??
                          30,
                    );
                  },
                  child: SubCategoryChipCategory(
                    text: "Accept".tr,
                    color: primaryColorConsulor,
                    fontSize: FontConstants.font_10,
                    isBackgroundDark: true,
                    shrinkWrap: true,
                  ),
                ),
                UIHelper.horizontalSpaceSm5,
                GestureDetector(
                  onTap: () {
                    showCounselorRejectBookingDialog(
                      context: context,
                      appointment: currentAppointment,
                      onRejected: () {},
                    );
                  },
                  child: SubCategoryChipCategory(
                    text: "Decline".tr,
                    color: Colors.red,
                    fontSize: FontConstants.font_10,
                    isBackgroundDark: true,
                    shrinkWrap: true,
                  ),
                ),
              ],
            ),
          ),
          _buildDeleteChip(context, currentAppointment),
        ],
      );
    }

    if (canJoin) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => _startCall(context, currentAppointment),
            child: SubCategoryChipCategory(
              text: "Join Now".tr,
              color: primaryColorConsulor,
              fontSize: FontConstants.font_12,
              isBackgroundDark: true,
              shrinkWrap: true,
            ),
          ),
          if (currentAppointment.isAppointment)
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: GestureDetector(
                onTap: () => _showRescheduleConfirmation(context),
                child: SubCategoryChipCategory(
                  text: "Reschedule".tr,
                  color: context.themed(Colors.white, darkSurfaceAltColor),
                  textColor: context.textPrimaryColor,
                  borderColor: Colors.grey,
                  shrinkWrap: true,
                ),
              ),
            ),
          _buildDeleteChip(context, currentAppointment),
        ],
      );
    }

    // Accepted but not joinable yet (scheduled countdown), or other statuses.
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        currentAppointment.isAppointment &&
                (currentAppointment.isAccepted ||
                    currentAppointment.isConfirmed)
            ? SubCategoryChip(
              text: _remainingTime,
              color: _remainingTimeColor,
            )
            : _buildRequestingStatusChip(currentAppointment),
        if (currentAppointment.isAppointment &&
            (currentAppointment.isAccepted || currentAppointment.isConfirmed))
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: GestureDetector(
              onTap: () => _showRescheduleConfirmation(context),
              child: SubCategoryChipCategory(
                text: "Reschedule".tr,
                color: context.themed(Colors.white, darkSurfaceAltColor),
                textColor: context.textPrimaryColor,
                borderColor: Colors.grey,
                shrinkWrap: true,
              ),
            ),
          )
        else if (currentAppointment.statusText ==
            enumServiceStatus.Declined.name)
          const SizedBox.shrink()
        else if (!currentAppointment.isConsultNow &&
            !currentAppointment.isPending)
          Padding(
            padding: const EdgeInsets.only(top: 8.0),
            child: SubCategoryChip(
              text: "End Session".tr,
              color: Colors.red,
            ),
          ),
        _buildDeleteChip(context, currentAppointment),
      ],
    );
  }

  // Check if this is a consult_now request (pending status)
  bool _isConsultNowRequest(AppointmentData apt) {
    return apt.type.toLowerCase() == 'consult_now' &&
        apt.statusText.toLowerCase() == 'pending' &&
        apt.counselorStatus.toLowerCase() == 'pending';
  }

  // Build the status chip with blinking animation for "Requesting" status
  Widget _buildRequestingStatusChip(AppointmentData currentAppointment) {
    final isRequesting = _isConsultNowRequest(currentAppointment);

    if (isRequesting) {
      // Start blinking animation if not already running
      if (!_blinkController.isAnimating) {
        _blinkController.repeat(reverse: true);
      }

      // Show blinking "Requesting" chip
      return AnimatedBuilder(
        animation: _blinkController,
        builder: (context, child) {
          return Opacity(
            opacity:
                0.5 +
                (_blinkController.value * 0.5), // Blink between 0.5 and 1.0
            child: SubCategoryChip(
              text: "Requesting".tr,
              color: _getStatusColor(),
            ),
          );
        },
      );
    } else {
      // Stop blinking animation if status changed
      if (_blinkController.isAnimating) {
        _blinkController.stop();
      }

      // Show normal status chip
      return SubCategoryChip(
        text: currentAppointment.statusText.tr,
        color: _getStatusColor(),
      );
    }
  }

  // View chat history for completed chat appointments (no coin deduction)
  void _viewChatHistory(BuildContext context) {
    final clientName =
        appointment.user?.displayName.isNotEmpty == true
            ? appointment.user!.displayName
            : 'Client';

    Get.to(
      () => ChatHistoryScreen(
        isCounselor: true,
        counselorName: clientName,
        appointmentId: appointment.id,
        counselorId: appointment.counselor.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Listen to provider updates to get fresh appointment data
    return Consumer<CounselorAppointmentProvider>(
      builder: (context, provider, child) {
        // Find the current appointment in the provider's list to get updated data
        final updatedAppointment = provider.appointments.firstWhere(
          (apt) => apt.id == appointment.id,
          orElse: () => appointment, // Fallback to original if not found
        );

        // Use updated appointment if found, otherwise use original
        final currentAppointment =
            updatedAppointment.id == appointment.id
                ? updatedAppointment
                : appointment;

        return GestureDetector(
          onTap: () {
            // Completed tab / finished sessions: body tap must not open call screens.
            // Details / View Chat use their own buttons.
            if (type == ConsultationTab.completed ||
                currentAppointment.isCompleted) {
              return;
            }

            if (currentAppointment.isConsultNow) {
              CounselorAppointmentUiHelpers.handleConsultNowBodyTap(
                context,
                currentAppointment,
                showAcceptDialog: () {
                  showCounselorAcceptBookingDialog(
                    context: context,
                    appointment: currentAppointment,
                    onAccepted: () {},
                    estimatedDurationMinutes:
                        CounselorAppointmentUiHelpers.durationMinutes(
                          currentAppointment,
                        ) ??
                        30,
                  );
                },
              );
              return;
            }

            if (currentAppointment.isPending) {
              Get.to(
                () => CounselorPendingBookingScreen(
                  appointment: currentAppointment,
                ),
              );
            } else if (currentAppointment.isConfirmed ||
                currentAppointment.isAccepted) {
              Get.to(
                () => CounselorReservationDetailsScreen(
                  appointment: currentAppointment,
                ),
              );
            } else {
              showDialog(
                context: context,
                builder:
                    (context) => AppointmentDetailsDialog(
                      appointment: currentAppointment,
                    ),
              );
            }
          },
          child: Card(
            shape: RoundedRectangleBorder(
              side: BorderSide(color: context.borderThemeColor(), width: .5),
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: EdgeInsets.all(15),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CustomText(
                                text: _clientNameLabel(currentAppointment),
                                align: TextAlign.start,
                                weight: FontWeightConstants.medium,
                              ),
                              UIHelper.horizontalSpaceSm,
                              type == ConsultationTab.reservation
                                  ?
                                  // SubCategoryChip(
                                  //   text: "Online",
                                  //   color: Colors.green,
                                  //   isHaveCircle: true,
                                  // )
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 10,
                                        height: 10,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color:
                                              currentAppointment
                                                          .user
                                                          ?.isOnline ==
                                                      true
                                                  ? GreenColor
                                                  : Colors.red,
                                        ),
                                      ),
                                      UIHelper.horizontalSpaceSm5,
                                      CustomText(
                                        text:
                                            currentAppointment.user?.isOnline ==
                                                    true
                                                ? "Online".tr
                                                : "Offline".tr,
                                        fontSize: FontConstants.font_12,
                                        color:
                                            currentAppointment.user?.isOnline ==
                                                    true
                                                ? greenColor
                                                : Colors.red,
                                      ),
                                    ],
                                  )
                                  : appointment.rating != -1
                                  ? MyRatingView(
                                    initialRating:
                                        appointment.rating.toDouble(),
                                    isAllowRating: false,
                                    itemSize: 12.0,
                                    fsize: FontConstants.font_12,
                                    text: appointment.rating.toStringAsFixed(1),
                                  )
                                  : Container(),
                            ],
                          ),
                          UIHelper.verticalSpaceSm5,
                          CustomText(
                            text: appointment.displayDateTime.tr,
                            fontSize: FontConstants.font_12,
                            color: context.textSecondaryColor(lightGREY),
                          ),
                          UIHelper.verticalSpaceSm5,
                          CustomText(
                            text:
                                "${(appointment.methodText).tr}${appointment.timeSlot?.displayTime != null ? ' · ${_formatDisplayTime(appointment.timeSlot!.displayTime)}' : ''}",
                            fontSize: FontConstants.font_12,
                            color: context.textSecondaryColor(lightGREY),
                          ),
                          UIHelper.verticalSpaceSm5,
                          type != ConsultationTab.reservation
                              ? CustomText(
                                text:
                                    appointment.counsultaionContent ??
                                    "${'Revenue:'.tr} $appCurrency${appointment.revenue?.toStringAsFixed(0) ?? '0'}"
                                        .tr,
                                fontSize: FontConstants.font_12,
                                color: greenColor,
                              )
                              : Container(),
                        ],
                      ),
                    ),

                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        type == ConsultationTab.completed
                            ? Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SubCategoryChip(
                                  text: 'Completed'.tr,
                                  color: greenColor,
                                ),
                                SizedBox(height: 8.h),
                                // Show View Chat button for chat method appointments
                                if (appointment.method.toLowerCase() == 'chat')
                                  GestureDetector(
                                    onTap: () => _viewChatHistory(context),
                                    child: Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.blue.shade50,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: Colors.blue.shade200,
                                          width: 1,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.chat_bubble_outline,
                                            color: Colors.blue.shade700,
                                            size: 12,
                                          ),
                                          SizedBox(width: 4),
                                          CustomText(
                                            text: "View Chat".tr,
                                            fontSize: FontConstants.font_11,
                                            weight: FontWeightConstants.bold,
                                            color: Colors.blue.shade700,
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                else
                                  MaterialButton(
                                    height: 30.h,
                                    shape: RoundedRectangleBorder(
                                      side: BorderSide(color: Colors.grey),
                                      borderRadius: BorderRadius.circular(30.r),
                                    ),
                                    onPressed: () {
                                      showClientDetailsDialog(
                                        context: context,
                                        appointment: currentAppointment,
                                      );
                                    },
                                    child: CustomText(
                                      text: 'Details'.tr,
                                      color: context.textPrimaryColor,
                                      fontSize: FontConstants.font_12,
                                    ),
                                  ),
                              ],
                            )
                            : _buildReservationActionColumn(
                              context,
                              currentAppointment,
                            ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // Show reschedule confirmation dialog
  void _showRescheduleConfirmation(BuildContext context) {
    UIHelper.showDialogOk(
      context,
      title: 'Reschedule Appointment'.tr,
      message: 'Are you sure you want to reschedule this appointment?'.tr,
      onConfirm: () {
        Get.back();
        _showRescheduleDialog(context);
      },
    );
  }

  // Show reschedule dialog with date and time slot selection
  void _showRescheduleDialog(BuildContext context) {
    showDialog(
      context: context,
      builder:
          (BuildContext context) =>
              _RescheduleDialog(appointment: widget.appointment),
    );
  }
}

// Reschedule Dialog Widget
class _RescheduleDialog extends StatefulWidget {
  final AppointmentData appointment;

  const _RescheduleDialog({Key? key, required this.appointment})
    : super(key: key);

  @override
  State<_RescheduleDialog> createState() => _RescheduleDialogState();
}

class _RescheduleDialogState extends State<_RescheduleDialog> {
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay = DateTime.now();
  String? selectedSlot;
  int? selectedSlotId;
  bool _isRescheduling = false;

  // Note: For fetching availability, we need section_id which is not available in the appointment
  // Using a default section_id = 1 for now. This should be updated based on your backend structure.
  final int _defaultSectionId = 1;

  @override
  void initState() {
    super.initState();
    _fetchAvailabilityForSelectedDate();
  }

  void _fetchAvailabilityForSelectedDate() {
    final bookingVm = Provider.of<BookingViewmodel>(context, listen: false);
    final dateStr = DateFormat(
      "yyyy-MM-dd",
    ).format(_selectedDay ?? DateTime.now());

    // Get counselor ID from appointment
    // For counselor side: use widget.appointment.user?.id (the user who booked)
    // For now, using counselor.id as we're on counselor side
    final counselorId = widget.appointment.counselor.id;

    setState(() {
      selectedSlot = null;
      selectedSlotId = null;
    });

    bookingVm.fetchAvailability(
      sectionId: _defaultSectionId,
      date: dateStr,
      counselorId: counselorId,
    );
  }

  Future<void> _rescheduleAppointment() async {
    if (selectedSlotId == null || _selectedDay == null) {
      Get.snackbar(
        'Error'.tr,
        'Please select a date and time slot'.tr,
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
      return;
    }

    setState(() {
      _isRescheduling = true;
    });

    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final token = userViewModel.userModel?.data.token;

      if (token == null) {
        throw Exception('Authentication token not found');
      }

      final headers = {'Authorization': 'Bearer $token'};

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiEndPoints.BASE_URL}reschedule-appointment'),
      );

      request.fields.addAll({
        'appointment_id': widget.appointment.id.toString(),
        'date': DateFormat('yyyy-MM-dd').format(_selectedDay!),
        'time_slot_id': selectedSlotId.toString(),
      });

      request.headers.addAll(headers);

      final response = await request.send();
      final responseBody = await response.stream.bytesToString();

      if (response.statusCode == 200) {
        final data = jsonDecode(responseBody);

        if (data['success'] == true) {
          Get.back(); // Close dialog
          Get.snackbar(
            'Success'.tr,
            data['message'] ?? 'Appointment rescheduled successfully'.tr,
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.green,
            colorText: Colors.white,
          );

          // Refresh appointments
          final provider = Provider.of<CounselorAppointmentProvider>(
            context,
            listen: false,
          );
          provider.fetchAppointments(context);
        } else {
          throw Exception(
            data['message'] ?? 'Failed to reschedule appointment',
          );
        }
      } else {
        throw Exception(
          'Failed to reschedule appointment: ${response.reasonPhrase}',
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error'.tr,
        e.toString(),
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      if (mounted) {
        setState(() {
          _isRescheduling = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    return AlertDialog(
      insetPadding: EdgeInsets.symmetric(horizontal: 20.r),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      content: Container(
        width: Get.width * 0.9,
        constraints: BoxConstraints(maxHeight: Get.height * 0.8),
        padding: EdgeInsets.all(20.r),
        decoration: BoxDecoration(
          color: isDarkMode ? theme.dialogBackgroundColor : Colors.white,
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Title
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CustomText(
                  text: 'Reschedule Appointment'.tr,
                  fontSize: FontConstants.font_18,
                  weight: FontWeightConstants.semiBold,
                  color: isDarkMode ? Colors.white : Colors.black,
                ),
                IconButton(
                  icon: Icon(
                    Icons.close,
                    color: isDarkMode ? Colors.white : Colors.black,
                  ),
                  onPressed: () => Get.back(),
                ),
              ],
            ),
            UIHelper.verticalSpaceMd,

            // Content
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Current appointment info
                    Container(
                      padding: EdgeInsets.all(12.r),
                      decoration: BoxDecoration(
                        color:
                            isDarkMode
                                ? Colors.grey.shade800
                                : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CustomText(
                            text: 'Current Appointment'.tr,
                            fontSize: FontConstants.font_14,
                            weight: FontWeightConstants.medium,
                            color: isDarkMode ? Colors.white70 : Colors.black87,
                          ),
                          UIHelper.verticalSpaceSm,
                          CustomText(
                            text:
                                '${widget.appointment.date} - ${widget.appointment.timeSlot?.displayTime ?? "N/A"}',
                            fontSize: FontConstants.font_13,
                            color: isDarkMode ? Colors.white : Colors.black,
                          ),
                        ],
                      ),
                    ),
                    UIHelper.verticalSpaceMd,

                    // Calendar
                    CustomText(
                      text: 'Select New Date'.tr,
                      fontSize: FontConstants.font_15,
                      weight: FontWeightConstants.medium,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                    UIHelper.verticalSpaceSm,
                    _buildCalendar(isDarkMode),
                    UIHelper.verticalSpaceMd,

                    // Time slots
                    CustomText(
                      text: 'Select Time Slot'.tr,
                      fontSize: FontConstants.font_15,
                      weight: FontWeightConstants.medium,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                    UIHelper.verticalSpaceSm,
                    _buildTimeSlots(isDarkMode),
                  ],
                ),
              ),
            ),

            UIHelper.verticalSpaceMd,

            // Action buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isRescheduling ? null : () => Get.back(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          isDarkMode ? darkBorderColor : Colors.grey.shade300,
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                    ),
                    child: CustomText(
                      text: 'Cancel'.tr,
                      fontSize: FontConstants.font_14,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                  ),
                ),
                UIHelper.horizontalSpaceSm,
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isRescheduling ? null : _rescheduleAppointment,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                    ),
                    child:
                        _isRescheduling
                            ? SizedBox(
                              width: 20.w,
                              height: 20.h,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                            : CustomText(
                              text: 'Confirm'.tr,
                              fontSize: FontConstants.font_14,
                              color: Colors.white,
                            ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendar(bool isDarkMode) {
    return TableCalendar(
      firstDay: DateTime.now(),
      lastDay: DateTime.now().add(Duration(days: 365)),
      focusedDay: _focusedDay,
      availableGestures: AvailableGestures.horizontalSwipe,
      locale: Get.locale!.languageCode == 'ko' ? 'ko_KR' : 'en_US',
      availableCalendarFormats: {
        CalendarFormat.week: 'Week'.tr,
        CalendarFormat.month: 'Month'.tr,
      },
      headerStyle: HeaderStyle(
        titleCentered: true,
        leftChevronVisible: true,
        rightChevronVisible: true,
        formatButtonVisible: true,
        titleTextStyle: textStyleRobotoRegular(
          color: isDarkMode ? Colors.white : Colors.black,
          fontSize: 14.0,
          weight: fontWeightBold,
        ),
        formatButtonTextStyle: textStyleRobotoRegular(
          color: Colors.white,
          fontSize: 14.0,
          weight: fontWeightBold,
        ),
        formatButtonDecoration: BoxDecoration(
          color: primaryColor,
          borderRadius: BorderRadius.circular(5),
        ),
        leftChevronIcon: Icon(
          Icons.chevron_left,
          color: isDarkMode ? Colors.white : Colors.black,
        ),
        rightChevronIcon: Icon(
          Icons.chevron_right,
          color: isDarkMode ? Colors.white : Colors.black,
        ),
      ),
      daysOfWeekStyle: DaysOfWeekStyle(
        decoration: BoxDecoration(shape: BoxShape.rectangle),
        weekdayStyle: textStyleRobotoRegular(
          color: isDarkMode ? Colors.white : Colors.black,
          fontSize: 13.5,
          weight: FontWeightConstants.medium,
        ),
        weekendStyle: textStyleRobotoRegular(
          color: Colors.red,
          fontSize: 13.5,
          weight: FontWeightConstants.medium,
        ),
      ),
      calendarFormat: _calendarFormat,
      daysOfWeekHeight: 20.0,
      calendarStyle: CalendarStyle(
        selectedTextStyle: textStyleRobotoRegular(
          color: Colors.white,
          fontSize: 14.0,
          weight: fontWeightBold,
        ),
        defaultTextStyle: textStyleRobotoRegular(
          color: isDarkMode ? Colors.white : Colors.black,
          fontSize: 14.0,
          weight: FontWeightConstants.regular,
        ),
        weekendTextStyle: textStyleRobotoRegular(
          color: Colors.red,
          fontSize: 14.0,
          weight: FontWeightConstants.regular,
        ),
        todayDecoration: BoxDecoration(
          shape: BoxShape.rectangle,
          borderRadius: BorderRadius.circular(10),
          color: primaryColor.withAlpha(100),
        ),
        selectedDecoration: BoxDecoration(
          shape: BoxShape.rectangle,
          borderRadius: BorderRadius.circular(10),
          color: primaryColor,
        ),
      ),
      selectedDayPredicate: (day) {
        return isSameDay(_selectedDay, day);
      },
      onDaySelected: (selectedDay, focusedDay) async {
        if (!selectedDay.isBefore(DateTime.now().subtract(Duration(days: 1)))) {
          setState(() {
            _selectedDay = selectedDay;
            _focusedDay = focusedDay;
          });
          _fetchAvailabilityForSelectedDate();
        }
      },
      onFormatChanged: (format) {
        if (_calendarFormat != format) {
          setState(() {
            _calendarFormat = format;
          });
        }
      },
      onPageChanged: (focusedDay) {
        _focusedDay = focusedDay;
      },
    );
  }

  Widget _buildTimeSlots(bool isDarkMode) {
    return Consumer<BookingViewmodel>(
      builder: (context, pr, child) {
        if (pr.isLoadingSlots) {
          return Center(
            child: Padding(
              padding: EdgeInsets.all(20.r),
              child: CircularProgressIndicator(),
            ),
          );
        }

        if (pr.slots.isEmpty) {
          return Center(
            child: Padding(
              padding: EdgeInsets.all(20.r),
              child: CustomText(
                text: 'No available slots for selected date'.tr,
                fontSize: FontConstants.font_13,
                color: isDarkMode ? Colors.white70 : Colors.grey.shade600,
              ),
            ),
          );
        }

        final groupedSlots = groupBookingSlotsByPeriod(pr.slots);

        return Container(
          width: Get.width,
          padding: EdgeInsets.symmetric(horizontal: 12.r),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Morning Section
              if (groupedSlots[kMorningPeriodKey]!.isNotEmpty) ...[
                CustomText(
                  text: "Morning Hours (00:00 - 11:30)".tr,
                  fontSize: FontConstants.font_14,
                  weight: FontWeightConstants.medium,
                  color: isDarkMode ? Colors.white70 : Colors.black87,
                ),
                UIHelper.verticalSpaceSm,
                _buildTimeSlotGrid(groupedSlots[kMorningPeriodKey]!, isDarkMode),
                UIHelper.verticalSpaceMd,
              ],

              // Afternoon Section
              if (groupedSlots[kAfternoonPeriodKey]!.isNotEmpty) ...[
                CustomText(
                  text: "Afternoon Hours (12:00 - 23:30)".tr,
                  fontSize: FontConstants.font_14,
                  weight: FontWeightConstants.medium,
                  color: isDarkMode ? Colors.white70 : Colors.black87,
                ),
                UIHelper.verticalSpaceSm,
                _buildTimeSlotGrid(groupedSlots[kAfternoonPeriodKey]!, isDarkMode),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildTimeSlotGrid(List<TimeSlot> slots, bool isDarkMode) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children:
          slots.map((slot) {
            final isSelected = selectedSlot == slot.label;

            Color backgroundColor;
            Color textColor;
            Color? borderColor;

            if (!slot.available) {
              backgroundColor =
                  isDarkMode ? darkSurfaceAltColor : Color(0xffF3F4F6);
              textColor = isDarkMode ? Colors.grey.shade600 : Color(0xffD1D5DB);
            } else if (isSelected) {
              backgroundColor = primaryColor;
              textColor = Colors.white;
              borderColor = primaryColor;
            } else {
              backgroundColor =
                  isDarkMode ? Colors.grey.shade800 : Color(0xffF3F4F6);
              textColor = isDarkMode ? Colors.white : Color(0xff374151);
            }

            return InkWell(
              onTap:
                  slot.available
                      ? () {
                        setState(() {
                          selectedSlot = slot.label;
                          selectedSlotId = slot.id;
                        });
                      }
                      : null,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(8),
                  border:
                      borderColor != null
                          ? Border.all(color: borderColor, width: 1.5)
                          : null,
                ),
                child: CustomText(
                  text: slot.label,
                  color: textColor,
                  fontSize: FontConstants.font_14,
                  weight:
                      isSelected
                          ? FontWeightConstants.semiBold
                          : FontWeightConstants.regular,
                ),
              ),
            );
          }).toList(),
    );
  }
}
