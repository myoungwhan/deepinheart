import 'package:deepinheart/Controller/Viewmodel/counselor_appointment_provider.dart';
import 'package:deepinheart/screens_consoler/models/appointment_model.dart';
import 'package:deepinheart/screens_consoler/widgets/consultation_management/consultaion_cardview.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'consultation_tab_bar.dart';
import 'consultation_calendar.dart';

class ConsultationManagementView extends StatefulWidget {
  const ConsultationManagementView({Key? key}) : super(key: key);

  @override
  _ConsultationManagementViewState createState() =>
      _ConsultationManagementViewState();
}

class _ConsultationManagementViewState
    extends State<ConsultationManagementView> {
  ConsultationTab selectedTab = ConsultationTab.reservation;
  DateTime? selectedDate;
  int _currentPage = 1;
  static const int _itemsPerPage = 10;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = Provider.of<CounselorAppointmentProvider>(
        context,
        listen: false,
      );
      provider.fetchAppointments(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,

      shape: RoundedRectangleBorder(
        side: BorderSide(width: 1, color: context.borderThemeColor()),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: SizedBox(
        width: double.infinity,

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CustomText(
                    align: TextAlign.start,
                    text: 'Consultation\nManagement'.tr,
                    fontSize: FontConstants.font_15,
                    height: 1.3,
                    weight: FontWeightConstants.semiBold,
                    color: context.themed(Color(0xFF111726), Colors.white),
                  ),
                  UIHelper.horizontalSpaceMd,
                  Expanded(
                    flex: 3,
                    child: ConsultationTabBar(
                      selectedTab: selectedTab,
                      onTabChanged: (tab) {
                        setState(() {
                          selectedTab = tab;
                          _currentPage =
                              1; // Reset to first page when switching tabs
                        });
                      },
                    ),
                  ),
                ],
              ),
            ),
            Divider(thickness: 1, color: context.borderThemeColor()),

            //UIHelper.verticalSpaceMd,

            // Content based on selected tab
            _buildTabContent(),
            UIHelper.verticalSpaceMd,
          ],
        ),
      ),
    );
  }

  Widget _buildTabContent() {
    return Consumer<CounselorAppointmentProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading) {
          return Padding(
            padding: EdgeInsets.all(50),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (provider.error != null) {
          return Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomText(
                    text: '${"Error".tr}: ${provider.error}',
                    color: Colors.red,
                    fontSize: FontConstants.font_14,
                  ),
                  UIHelper.verticalSpaceSm,
                  ElevatedButton(
                    onPressed: () => provider.fetchAppointments(context),
                    child: CustomText(text: 'Retry'.tr),
                  ),
                ],
              ),
            ),
          );
        }

        switch (selectedTab) {
          case ConsultationTab.reservation:
            final reservationData = _reservationDashboardData(
              provider.appointments,
            );
            return _buildAppointmentList(
              reservationData.appointments,
              consultNowRequestCountsByAppointmentId:
                  reservationData.consultNowCountByAppointmentId,
            );

          case ConsultationTab.completed:
            return _buildAppointmentList(provider.completedAppointments);

          case ConsultationTab.schedule:
            return _buildScheduleView(provider);
        }
      },
    );
  }

  Widget _buildAppointmentList(
    List<AppointmentData> appointments, {
    Map<int, int>? consultNowRequestCountsByAppointmentId,
  }) {
    if (appointments.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(50),
        child: Center(
          child: CustomText(
            text: 'No consultation reservation data available yet.'.tr,
            color: context.textSecondaryColor(lightGREY),
            fontSize: FontConstants.font_14,
          ),
        ),
      );
    }

    // Calculate pagination
    final totalPages = (appointments.length / _itemsPerPage).ceil();
    final startIndex = (_currentPage - 1) * _itemsPerPage;
    final endIndex = (startIndex + _itemsPerPage).clamp(0, appointments.length);
    final paginatedAppointments = appointments.sublist(startIndex, endIndex);

    return Column(
      children: [
        for (final appointment in paginatedAppointments)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: ConsultaionCardview(
              key: ValueKey(appointment.id),
              type: selectedTab,
              appointment: appointment,
              consultNowRequestCount:
                  consultNowRequestCountsByAppointmentId?[appointment.id],
            ),
          ),
        if (appointments.length > _itemsPerPage) ...[
          UIHelper.verticalSpaceSm,
          _buildPaginationControls(totalPages, appointments.length),
        ],
      ],
    );
  }

  Widget _buildPaginationControls(int totalPages, int totalItems) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: context.surfaceAltColor(Colors.grey.shade50),
        border: Border(
          top: BorderSide(color: context.borderThemeColor(), width: 1),
        ),
      ),
      child: Row(
        children: [
          // Page info - Flexible to prevent overflow
          Flexible(
            flex: 2,
            child: Text(
              '${"Page".tr} $_currentPage / $totalPages (${totalItems} ${"items".tr})',
              style: TextStyle(
                fontSize: FontConstants.font_12,
                color: context.textSecondaryColor(Colors.grey.shade700),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(width: 8.w),
          // Navigation buttons - Scrollable if needed
          Flexible(
            flex: 3,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Previous button
                  IconButton(
                    icon: Icon(Icons.chevron_left),
                    onPressed:
                        _currentPage > 1
                            ? () {
                              setState(() {
                                _currentPage--;
                              });
                            }
                            : null,
                    color:
                        _currentPage > 1 ? primaryColorConsulor : Colors.grey,
                    iconSize: 24,
                    padding: EdgeInsets.all(4.w),
                    constraints: BoxConstraints(
                      minWidth: 32.w,
                      minHeight: 32.h,
                    ),
                  ),
                  // Page numbers (show max 5 page numbers)
                  ...List.generate(totalPages > 5 ? 5 : totalPages, (index) {
                    int pageNumber;
                    if (totalPages <= 5) {
                      pageNumber = index + 1;
                    } else {
                      // Show pages around current page
                      if (_currentPage <= 3) {
                        pageNumber = index + 1;
                      } else if (_currentPage >= totalPages - 2) {
                        pageNumber = totalPages - 4 + index;
                      } else {
                        pageNumber = _currentPage - 2 + index;
                      }
                    }

                    final isCurrentPage = pageNumber == _currentPage;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _currentPage = pageNumber;
                        });
                      },
                      child: Container(
                        width: 32.w,
                        height: 32.h,
                        margin: EdgeInsets.symmetric(horizontal: 2.w),
                        decoration: BoxDecoration(
                          color:
                              isCurrentPage ? primaryColor : Colors.transparent,
                          borderRadius: BorderRadius.circular(8.r),
                          border: Border.all(
                            color:
                                isCurrentPage
                                    ? primaryColor
                                    : context.borderThemeColor(
                                      Colors.grey.shade300,
                                    ),
                            width: 1,
                          ),
                        ),
                        child: Center(
                          child: CustomText(
                            text: '$pageNumber',
                            fontSize: FontConstants.font_12,
                            color:
                                isCurrentPage
                                    ? Colors.white
                                    : context.textSecondaryColor(
                                      Colors.grey.shade700,
                                    ),
                            weight:
                                isCurrentPage
                                    ? FontWeightConstants.semiBold
                                    : FontWeightConstants.regular,
                          ),
                        ),
                      ),
                    );
                  }),
                  // Next button
                  IconButton(
                    icon: Icon(Icons.chevron_right),
                    onPressed:
                        _currentPage < totalPages
                            ? () {
                              setState(() {
                                _currentPage++;
                              });
                            }
                            : null,
                    color:
                        _currentPage < totalPages ? primaryColor : Colors.grey,
                    iconSize: 24,
                    padding: EdgeInsets.all(4.w),
                    constraints: BoxConstraints(
                      minWidth: 32.w,
                      minHeight: 32.h,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Booked appointments: show all. [consult_now]: one row per client (user), newest only,
  /// with [consultNowCountByAppointmentId] on that row's appointment id = total consult_now
  /// requests from that client in the open (non-confirmed) list.
  _ReservationDashboardData _reservationDashboardData(
    List<AppointmentData> appointments,
  ) {
    final open = appointments.where((a) {
      final status = a.status.toLowerCase();
      return status != 'confirmed' &&
          status != 'canceled' &&
          status != 'cancelled';
    }).toList();

    final booked = open.where((a) => !a.isConsultNow).toList();
    final consultNow = open.where((a) => a.isConsultNow).toList();

    final Map<String, int> consultCountByClientKey = {};
    for (final c in consultNow) {
      final key = _consultNowGroupKey(c);
      consultCountByClientKey[key] = (consultCountByClientKey[key] ?? 0) + 1;
    }

    // Newest open row per client (highest id) so method/channel match the
    // user's latest request — not an older accepted voice over a new video.
    final Map<String, AppointmentData> latestConsultByClient = {};
    for (final c in consultNow) {
      final key = _consultNowGroupKey(c);
      final existing = latestConsultByClient[key];
      if (existing == null || c.id > existing.id) {
        latestConsultByClient[key] = c;
      }
    }

    final Map<int, int> countByAppointmentId = {};
    for (final e in latestConsultByClient.entries) {
      final total = consultCountByClientKey[e.key] ?? 1;
      countByAppointmentId[e.value.id] = total;
    }

    final merged = [...booked, ...latestConsultByClient.values];
    merged.sort(_compareNewestFirst);
    return _ReservationDashboardData(merged, countByAppointmentId);
  }

  /// Groups consult-now rows by client (user id, else name, else this row only).
  String _consultNowGroupKey(AppointmentData a) {
    final u = a.user;
    if (u != null) {
      if (u.id != 0) return 'id:${u.id}';
      final n = u.displayName.trim();
      if (n.isNotEmpty) return 'name:$n';
    }
    return 'solo:${a.id}';
  }

  DateTime? _latestActivityDateTime(AppointmentData a) {
    try {
      if (a.date != null && a.date!.trim().isNotEmpty) {
        final d = DateTime.parse(a.date!);
        final st = a.startTime;
        if (st != null && st.trim().isNotEmpty) {
          final parsed = DateTime.tryParse(st);
          if (parsed != null) {
            return DateTime(
              d.year,
              d.month,
              d.day,
              parsed.hour,
              parsed.minute,
              parsed.second,
            );
          }
        }
        return d;
      }
      final st = a.startTime;
      if (st != null && st.trim().isNotEmpty) {
        final parsed = DateTime.tryParse(st);
        if (parsed != null) return parsed;
      }
    } catch (_) {}
    return null;
  }

  /// Negative if [a] should appear before [b] (newer / higher priority first).
  int _compareNewestFirst(AppointmentData a, AppointmentData b) {
    final da = _latestActivityDateTime(a);
    final db = _latestActivityDateTime(b);
    if (da != null && db != null) {
      final c = da.compareTo(db);
      if (c != 0) return -c;
    } else if (da != null) {
      return -1;
    } else if (db != null) {
      return 1;
    }
    return b.id.compareTo(a.id);
  }

  Widget _buildScheduleView(CounselorAppointmentProvider provider) {
    final consultationDates = provider.appointmentDates;

    return ConsultationCalendar(
      selectedDate: selectedDate,
      onDateSelected: (date) {
        setState(() {
          selectedDate = date;
        });
      },
      consultationDates: consultationDates,
    );
  }
}

class _ReservationDashboardData {
  final List<AppointmentData> appointments;
  final Map<int, int> consultNowCountByAppointmentId;

  const _ReservationDashboardData(
    this.appointments,
    this.consultNowCountByAppointmentId,
  );
}
