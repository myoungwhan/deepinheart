import 'package:deepinheart/Controller/Viewmodel/payment_provider.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/screens/mypage/coins/coin_charging_screen.dart';
import 'package:deepinheart/screens/mypage/views/custom_chip_selection.dart';
import 'package:deepinheart/services/kst_date_time_service.dart';
import 'package:deepinheart/views/custom_appbar.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/custom_button.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:provider/provider.dart';
import 'dart:math' as math;

class CoinHistoryPage extends StatefulWidget {
  @override
  _CoinHistoryPageState createState() => _CoinHistoryPageState();
}

class _CoinHistoryPageState extends State<CoinHistoryPage>
    with SingleTickerProviderStateMixin {
  int _selectedPeriodIndex = -1;
  DateTime? _fromDate;
  DateTime? _toDate;
  String _sortOrder = 'Latest';
  final List<String> _periods = [
    'Last 1 Month',
    'Last 3 Months',
    'Last 6 Months',
  ];
  final List<String> _sortOptions = ['Latest', 'Oldest'];

  // API data
  bool _isLoading = true;
  int _totalAvailable = 0;
  List<CoinHistoryItem> _histories = [];

  @override
  void initState() {
    super.initState();
    _fetchCoinHistory();
  }

  String _formatCoins(int value) {
    return value.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
  }

  void _applyPeriodToDateRange(int periodIndex) {
    final now = KstDateTimeService.nowKst();
    final todayStart = KstDateTimeService.kstDateOnly(now.year, now.month, now.day);

    final months = switch (periodIndex) {
      0 => 1,
      1 => 3,
      2 => 6,
      _ => 0,
    };

    if (months <= 0) return;

    // Approximate months as 30-day blocks to match filtering logic.
    final from = todayStart.subtract(Duration(days: 30 * months));
    _fromDate = from;
    _toDate = todayStart;
  }

  Future<void> _fetchCoinHistory() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final paymentProvider = Provider.of<PaymentProvider>(
        context,
        listen: false,
      );
      final response = await paymentProvider.fetchCoinHistory();

      final data = response['data'];
      final message = (response['message'] ?? '').toString().toLowerCase();
      final isEmptyHistory =
          response['success'] != true &&
          (data == null ||
              (data is Map &&
                  ((data['histories'] as List?)?.isEmpty ?? true))) &&
          (message.contains('not found') || message.contains('no history'));

      if ((response['success'] == true && data != null) || isEmptyHistory) {
        final historyData = data is Map ? data : <String, dynamic>{};
        setState(() {
          _totalAvailable = math.max(
            0,
            historyData['total_available'] is int
                ? historyData['total_available'] as int
                : int.tryParse('${historyData['total_available'] ?? 0}') ?? 0,
          );

          _histories =
              (historyData['histories'] as List?)
                  ?.map((item) => CoinHistoryItem.fromJson(item))
                  .toList() ??
              [];

          _isLoading = false;
        });

        if (mounted) {
          await Provider.of<UserViewModel>(
            context,
            listen: false,
          ).fetchUserData();
        }
      } else {
        setState(() {
          _isLoading = false;
        });
        UIHelper.showBottomFlash(
          context,
          title: 'Error',
          message: response['message'] ?? 'Failed to fetch coin history',
          isError: true,
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      UIHelper.showBottomFlash(
        context,
        title: 'Error',
        message: 'Failed to load coin history: $e',
        isError: true,
      );
    }
  }

  List<CoinHistoryItem> get _periodItems {
    List<CoinHistoryItem> filtered = List.from(_histories);

    final months = switch (_selectedPeriodIndex) {
      0 => 1,
      1 => 3,
      2 => 6,
      _ => 0,
    };
    if (months > 0) {
      final cutoff =
          KstDateTimeService.nowKst().subtract(Duration(days: 30 * months));
      filtered = filtered.where((item) {
        return item.dateTime.isAfter(cutoff) ||
            item.dateTime.isAtSameMomentAs(cutoff);
      }).toList();
    }

    if (_fromDate != null) {
      filtered =
          filtered.where((item) {
            return item.dateTime.isAfter(_fromDate!) ||
                item.dateTime.isAtSameMomentAs(_fromDate!);
          }).toList();
    }

    if (_toDate != null) {
      filtered =
          filtered.where((item) {
            final endOfDay = DateTime(
              _toDate!.year,
              _toDate!.month,
              _toDate!.day,
              23,
              59,
              59,
            );
            return item.dateTime.isBefore(endOfDay) ||
                item.dateTime.isAtSameMomentAs(endOfDay);
          }).toList();
    }

    return filtered;
  }

  int get _periodTotalCharging => _periodItems
      .where((item) => item.action == 'charge')
      .fold(0, (sum, item) => sum + item.coins.abs());

  int get _periodTotalSpend {
    final used = _periodItems
        .where((item) => item.action == 'used')
        .fold(0, (sum, item) => sum + item.coins.abs());
    final refund = _periodItems
        .where((item) => item.action == 'refund')
        .fold(0, (sum, item) => sum + item.coins.abs());
    return math.max(0, used - refund);
  }

  List<CoinHistoryItem> get _filteredItems {
    final filtered = List<CoinHistoryItem>.from(_periodItems);

    if (_sortOrder == 'Latest') {
      filtered.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    } else {
      filtered.sort((a, b) => a.dateTime.compareTo(b.dateTime));
    }

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.themed(Color(0xffF9FAFB), darkScaffoldColor),
      appBar: customAppBar(
        isLogo: false,
        centerTitle: false,
        title: "Coin History".tr,
        action: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              width: 120.0,
              height: 36.0,
              child: CustomButton(
                () {
                  // recharge action
                  Get.to(CoinChargingScreen());
                },
                text: 'Recharge'.tr,
                fsize: FontConstants.font_14,
              ),
            ),
          ),
        ],
      ),
      body:
          _isLoading
              ? Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                ),
              )
              : SafeArea(
                child: RefreshIndicator(
                  onRefresh: _fetchCoinHistory,
                  child: Column(
                    children: [
                      // Summary card
                      UIHelper.verticalSpaceMd,
                      Padding(
                        padding: const EdgeInsets.all(15),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: context.surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(color: Colors.black12, blurRadius: 4),
                            ],
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    CustomText(
                                      text: 'Available Coins'.tr,
                                      fontSize: FontConstants.font_14,
                                      color: context.textSecondaryColor(
                                        lightGREY,
                                      ),
                                    ),
                                    UIHelper.verticalSpaceSm5,
                                    CustomText(
                                      text:
                                          '${_formatCoins(_totalAvailable)} ${'Coins'.tr}',
                                      fontSize: FontConstants.font_20,
                                      weight: FontWeightConstants.bold,
                                      color: primaryColor,
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    CustomText(
                                      text: 'Total Charging'.tr,
                                      fontSize: FontConstants.font_12,
                                      color: context.textSecondaryColor(
                                        lightGREY,
                                      ),
                                    ),
                                    UIHelper.verticalSpaceSm5,
                                    CustomText(
                                      text:
                                          '${_formatCoins(_periodTotalCharging)} ${'Coins'.tr}',
                                      fontSize: FontConstants.font_14,
                                      weight: FontWeightConstants.semiBold,
                                      color: Colors.green.shade700,
                                    ),
                                    UIHelper.verticalSpaceSm5,
                                    CustomText(
                                      text: 'Total Spend'.tr,
                                      fontSize: FontConstants.font_12,
                                      color: context.textSecondaryColor(
                                        lightGREY,
                                      ),
                                    ),
                                    UIHelper.verticalSpaceSm5,
                                    CustomText(
                                      text:
                                          '${_formatCoins(_periodTotalSpend)} ${'Coins'.tr}',
                                      fontSize: FontConstants.font_14,
                                      weight: FontWeightConstants.semiBold,
                                      color: Colors.red.shade700,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Period tabs
                      //   UIHelper.verticalSpaceMd,
                      Card(
                        child: Padding(
                          padding: EdgeInsets.all(12.r),
                          child: Column(
                            children: [
                              CustomSelectionChip(
                                chips: _periods,
                                selectedChip:
                                    _selectedPeriodIndex >= 0
                                        ? _periods[_selectedPeriodIndex]
                                        : '',
                                onSelected: (value) {
                                  setState(() {
                                    if (value == 'All') {
                                      _selectedPeriodIndex = -1;
                                      _fromDate = null;
                                      _toDate = null;
                                      return;
                                    }
                                    final idx = _periods.indexWhere(
                                      (e) => e == value,
                                    );
                                    if (idx >= 0) {
                                      _selectedPeriodIndex = idx;
                                      _applyPeriodToDateRange(idx);
                                    }
                                  });
                                },
                              ),

                              UIHelper.verticalSpaceMd,

                              // Date pickers
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: CustomDatePicker(
                                        initialDate: _fromDate,
                                        onDateChanged: (newDate) {
                                          setState(() {
                                            _fromDate = newDate;
                                          });
                                        },
                                        label: 'From Date'.tr,
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: CustomText(
                                        text: '~',
                                        fontSize: 16,
                                        weight: FontWeight.w500,
                                        color: context.textPrimaryColor,
                                      ),
                                    ),
                                    Expanded(
                                      child: CustomDatePicker(
                                        initialDate: _toDate,
                                        onDateChanged: (newDate) {
                                          setState(() {
                                            _toDate = newDate;
                                          });
                                        },
                                        label: 'To Date'.tr,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      UIHelper.verticalSpaceSm,

                      // Sort + Label
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            CustomText(
                              text: 'Coin/Coupon Usage History'.tr,
                              fontSize: FontConstants.font_16,
                              weight: FontWeightConstants.bold,
                              color: context.textPrimaryColor,
                            ),
                            Spacer(),
                            DropdownButton<String>(
                              value: _sortOrder,
                              underline: SizedBox(),
                              borderRadius: BorderRadius.circular(5),
                              items:
                                  _sortOptions
                                      .map(
                                        (s) => DropdownMenuItem(
                                          value: s,
                                          child: CustomText(
                                            text: s.tr,
                                            fontSize: 14,
                                            weight: FontWeight.w400,
                                            color: context.textPrimaryColor,
                                          ),
                                        ),
                                      )
                                      .toList(),
                              onChanged: (v) => setState(() => _sortOrder = v!),
                            ),
                          ],
                        ),
                      ),

                      UIHelper.verticalSpaceSm,

                      // History List
                      Expanded(
                        child: Card(
                          child: Padding(
                            padding: EdgeInsets.all(10.r),
                            child:
                                _filteredItems.isEmpty
                                    ? Center(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.history,
                                            size: 64,
                                            color: Colors.grey[400],
                                          ),
                                          UIHelper.verticalSpaceMd,
                                          CustomText(
                                            text: 'No history found'.tr,
                                            fontSize: FontConstants.font_16,
                                            weight: FontWeightConstants.medium,
                                            color: Colors.grey[600],
                                          ),
                                        ],
                                      ),
                                    )
                                    : ListView.separated(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                      ),
                                      itemCount: _filteredItems.length,
                                      separatorBuilder:
                                          (_, __) => Divider(thickness: 0.2),
                                      itemBuilder: (ctx, i) {
                                        final item = _filteredItems[i];
                                        final isNegative = item.coins < 0;
                                        final color =
                                            isNegative
                                                ? Colors.red
                                                : Colors.green;
                                        final sign = isNegative ? '' : '+';

                                        return Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 5,
                                            top: 5,
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    CustomText(
                                                      text:
                                                          item.action ==
                                                                  "charge"
                                                              ? item.title.tr
                                                              : (item.title
                                                                      .trim()
                                                                      .isNotEmpty
                                                                  ? item.title
                                                                      .tr
                                                                  : (item.category) +
                                                                      " " +
                                                                      "Consultation"
                                                                          .tr),
                                                      fontSize: 14,
                                                      weight: FontWeight.w500,
                                                      color:
                                                          context
                                                              .textPrimaryColor,
                                                    ),
                                                    UIHelper.verticalSpaceSm5,
                                                    CustomText(
                                                      text: item.displayCreatedAt,
                                                      fontSize: 12,
                                                      weight: FontWeight.w400,
                                                      color: Colors.grey[600]!,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.end,
                                                children: [
                                                  CustomText(
                                                    text:
                                                        '$sign${item.coins.abs()} ${'Coins'.tr}',
                                                    fontSize: 14,
                                                    weight: FontWeight.w600,
                                                    color: color,
                                                  ),
                                                  UIHelper.verticalSpaceSm5,
                                                  CustomText(
                                                    text:
                                                        (item.action.capitalizeFirst ??
                                                                item.action)
                                                            .tr,
                                                    fontSize: 12,
                                                    weight: FontWeight.w400,
                                                    color: Colors.grey[600]!,
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
    );
  }
}

// Coin History Item Model
class CoinHistoryItem {
  final int id;
  final String title;
  final String action;
  final int coins;
  final String createdAt;
  final DateTime dateTime;
  final String category;

  CoinHistoryItem({
    required this.id,
    required this.title,
    required this.action,
    required this.coins,
    required this.createdAt,
    required this.dateTime,
    required this.category,
  });

  factory CoinHistoryItem.fromJson(Map<String, dynamic> json) {
    final createdAt = (json['created_at'] ?? '').toString();

    DateTime parsedDate = DateTime.fromMillisecondsSinceEpoch(0);
    if (createdAt.isNotEmpty) {
      try {
        parsedDate = KstDateTimeService.parseApiDateTime(createdAt);
      } catch (_) {
        debugPrint('Error parsing date: $createdAt');
        parsedDate = DateTime.fromMillisecondsSinceEpoch(0);
      }
    }

    return CoinHistoryItem(
      id: json['id'] ?? 0,
      title: json['title'] ?? '',
      action: json['action'] ?? '',
      coins: int.tryParse(json['coins'].toString()) ?? 0,
      createdAt: createdAt,
      dateTime: parsedDate,
      category: json['category'] ?? '',
    );
  }

  /// Locale-aware label for list rows (never ML-translate raw API date strings).
  String get displayCreatedAt {
    if (dateTime.millisecondsSinceEpoch > 0) {
      return CoinHistoryItem.formatDisplayDate(dateTime);
    }
    return createdAt;
  }

  static String formatDisplayDate(DateTime dateTime) {
    return KstDateTimeService.formatDateTime(dateTime);
  }
}

class CustomDatePicker extends StatelessWidget {
  final DateTime? initialDate;
  final ValueChanged<DateTime?> onDateChanged;
  final String label;

  const CustomDatePicker({
    Key? key,
    required this.initialDate,
    required this.onDateChanged,
    required this.label,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    DateFormat df = DateFormat('yyyy-MM-dd'); // Date format for display

    return GestureDetector(
      onTap: () async {
        DateTime? selectedDate = await _pickDate(context);
        if (selectedDate != null) {
          onDateChanged(selectedDate);
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: context.surfaceAltColor(Colors.grey[100]!),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today, size: 16, color: Colors.grey),
            SizedBox(width: 8),
            Text(
              initialDate == null ? '– $label –' : df.format(initialDate!),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: context.themed(Colors.black87, Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Method to show the date picker dialog
  Future<DateTime?> _pickDate(BuildContext context) async {
    DateTime initialDate = this.initialDate ?? KstDateTimeService.nowKst();
    DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );

    return pickedDate;
  }
}
