import 'dart:convert';

import 'package:deepinheart/Controller/Model/bank_account_model.dart';
import 'package:deepinheart/Controller/Model/revenue_statements_model.dart';
import 'package:deepinheart/Controller/Viewmodel/counselor_appointment_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/setting_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:http/http.dart' as http;
import 'package:deepinheart/screens_consoler/revenues/revenue_formatters.dart';
import 'package:deepinheart/screens_consoler/revenues/widgets/revenue_hero_summary_card.dart';
import 'package:deepinheart/screens_consoler/revenues/widgets/revenue_history_section.dart';
import 'package:deepinheart/screens_consoler/revenues/widgets/revenue_info_cards.dart';
import 'package:deepinheart/screens_consoler/revenues/widgets/revenue_secondary_stat_cards.dart';
import 'package:deepinheart/screens_consoler/revenues/widgets/revenue_withdraw_section.dart';
import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/consuler_custom_nav_bar.dart';
import 'package:deepinheart/views/root_tab_exit_scope.dart';
import 'package:deepinheart/views/custom_appbar.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

class RevenueSattlementsScreen extends StatefulWidget {
  const RevenueSattlementsScreen({Key? key}) : super(key: key);

  @override
  _RevenueSattlementsScreenState createState() =>
      _RevenueSattlementsScreenState();
}

class _RevenueSattlementsScreenState extends State<RevenueSattlementsScreen> {
  TextEditingController _withdrawalController = TextEditingController();
  double _requestAmount = 0.0;
  double _feeAmount = 0.0;
  double _netAmount = 0.0;

  // API data
  bool _isLoading = true;
  RevenueStatementsData? _revenueData;

  // Convenience getters
  int get _accumulatedCoins => _revenueData?.accumulatedCoins ?? 0;
  int get _thisMonthCoins => _revenueData?.thisMonthCoins ?? 0;
  int get _lastMonthCoins => _revenueData?.lastMonthCoins ?? 0;
  int get _withdrawableCoins => _revenueData?.withdrawable_coins ?? 0;
  int get _lockedCoins => _revenueData?.lockedCoins ?? 0;
  int get _averageSessionMinutes =>
      _revenueData?.activityStatistics?.averageConsultationTime ?? 0;
  int get _totalConsultations =>
      _revenueData?.activityStatistics?.totalConsultation ?? 0;
  List<ConsultationHistoryItem> get _consultationHistory =>
      _revenueData?.consultationHistory ?? [];
  List<WithdrawHistoryItem> get _withdrawHistory =>
      _revenueData?.withdrawHistory ?? [];

  // Tab state
  int _selectedTab = 0; // 0 for Consultation History, 1 for Withdrawal History

  // Consultation Filter states
  DateTime? _consultationFromDate;
  DateTime? _consultationToDate;
  String _consultationStatusFilter =
      'All'; // All, Completed, Pending, Cancelled

  // Withdrawal Filter states
  DateTime? _withdrawalFromDate;
  DateTime? _withdrawalToDate;
  String _withdrawalStatusFilter = 'All'; // All, Completed, Processing

  // Bank Account
  BankAccount? _bankAccount;
  bool _isLoadingBankAccount = false;

  // Withdrawal validation
  String? _coinsError;

  // Pagination state
  int _consultationCurrentPage = 1;
  int _withdrawalCurrentPage = 1;
  static const int _itemsPerPage = 10;

  @override
  void initState() {
    super.initState();
    _withdrawalController.addListener(_calculateAmounts);
    _fetchRevenueData();
    _fetchBankAccount();
  }

  Future<void> _fetchRevenueData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final counselorId = userViewModel.userModel?.data.id;

      if (counselorId == null) {
        throw Exception('Counselor ID not found');
      }

      final provider = Provider.of<CounselorAppointmentProvider>(
        context,
        listen: false,
      );

      final data = await provider.fetchRevenueStatements(
        context: context,
        counselorId: counselorId,
      );

      setState(() {
        _revenueData = data;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      UIHelper.showBottomFlash(
        context,
        title: 'Error'.tr,
        message: '${'Failed to load revenue data:'.tr} $e',
        isError: true,
      );
    }
  }

  void _calculateAmounts() {
    setState(() {
      final coinsText = _withdrawalController.text.trim();
      final settingProvider = Provider.of<SettingProvider>(
        context,
        listen: false,
      );
      final minCoins = settingProvider.minWithdrawalCoins;
      final feeRate = settingProvider.withdrawalFeeRate;
      final parsedCoins = RevenueFormatters.parseCoins(coinsText);

      if (parsedCoins != null && parsedCoins > 0) {
        _requestAmount = settingProvider.calculateCoinValue(parsedCoins);
        _feeAmount = _requestAmount * feeRate;
        _netAmount = _requestAmount - _feeAmount;
      } else {
        _requestAmount = 0.0;
        _feeAmount = 0.0;
        _netAmount = 0.0;
      }

      if (coinsText.isEmpty) {
        _coinsError = null;
      } else if (parsedCoins == null || parsedCoins <= 0) {
        _coinsError = 'Please enter a valid number of coins'.tr;
      } else if (parsedCoins > _withdrawableCoins) {
        _coinsError =
            '${'Cannot exceed available balance'.tr} ($_withdrawableCoins ${'coins'.tr})';
      } else if (parsedCoins < minCoins) {
        final formattedMin = RevenueFormatters.formatCoins(minCoins);
        _coinsError =
            '${'Minimum withdrawal'.tr}: $formattedMin ${'coins'.tr}';
      } else {
        _coinsError = null;
      }
    });
  }

  /// Fetch bank account from API
  Future<void> _fetchBankAccount() async {
    setState(() {
      _isLoadingBankAccount = true;
    });

    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final token = userViewModel.userModel?.data.token;

      if (token == null || token.isEmpty) {
        debugPrint('❌ Bank Account API: No token available');
        setState(() {
          _isLoadingBankAccount = false;
        });
        return;
      }

      final response = await http.get(
        Uri.parse('${ApiEndPoints.BASE_URL}bank-accounts'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          final model = BankAccountModel.fromJson(data);
          setState(() {
            _bankAccount = model.data;
            _isLoadingBankAccount = false;
          });
          debugPrint('✅ Bank Account fetched successfully');
        } else {
          debugPrint('❌ Bank Account API error: ${data['message']}');
          setState(() {
            _isLoadingBankAccount = false;
          });
        }
      } else {
        debugPrint(
          '❌ Bank Account API failed: ${response.statusCode} - ${response.body}',
        );
        setState(() {
          _isLoadingBankAccount = false;
        });
      }
    } catch (e) {
      debugPrint('❌ Error fetching bank account: $e');
      setState(() {
        _isLoadingBankAccount = false;
      });
    }
  }

  /// Add or update bank account
  Future<void> _addOrUpdateBankAccount({
    required String bankName,
    required String accountNumber,
    required String holderName,
  }) async {
    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final token = userViewModel.userModel?.data.token;

      if (token == null || token.isEmpty) {
        Get.snackbar(
          'Error'.tr,
          'User not authenticated'.tr,
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return;
      }

      // Show loading
      Get.dialog(
        Center(child: CircularProgressIndicator()),
        barrierDismissible: false,
      );

      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiEndPoints.BASE_URL}bank-account'),
      );

      request.headers['Authorization'] = 'Bearer $token';
      request.fields['bank_name'] = bankName;
      request.fields['account_number'] = accountNumber;
      request.fields['holder_name'] = holderName;

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      // Close loading
      Get.back();

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        if (data['success'] == true) {
          Get.snackbar(
            'Success'.tr,
            'Bank account saved successfully'.tr,
            snackPosition: SnackPosition.TOP,
            backgroundColor: Colors.green,
            colorText: Colors.white,
          );
          // Refresh bank account data
          _fetchBankAccount();
        } else {
          Get.snackbar(
            'Error'.tr,
            data['message'] ?? 'Failed to save bank account'.tr,
            snackPosition: SnackPosition.TOP,
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
        }
      } else {
        final data = jsonDecode(response.body);
        Get.snackbar(
          'Error',
          data['message'] ?? 'Failed to save bank account',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    } catch (e) {
      Get.back(); // Close loading if open
      debugPrint('❌ Error saving bank account: $e');
      Get.snackbar(
        'Error'.tr,
        'Failed to save bank account. Please try again.'.tr,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  /// Request withdrawal API call
  Future<void> _requestWithdrawal() async {
    if (_withdrawableCoins <= 0) {
      Get.snackbar(
        'Error'.tr,
        'No withdrawable coins available'.tr,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    // Check if there's a validation error
    if (_coinsError != null) {
      Get.snackbar(
        'Error'.tr,
        _coinsError!,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    // Validate coins input
    final coinsText = _withdrawalController.text.trim();
    if (coinsText.isEmpty) {
      Get.snackbar(
        'Error'.tr,
        'Please enter coins to withdraw'.tr,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    final coins = RevenueFormatters.parseCoins(coinsText);
    if (coins == null || coins <= 0) {
      Get.snackbar(
        'Error'.tr,
        'Please enter a valid number of coins'.tr,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    // Check if coins exceed available balance
    if (coins > _withdrawableCoins) {
      Get.snackbar(
        'Error'.tr,
        '${'Insufficient coins. You have'.tr} $_withdrawableCoins ${'coins available.'.tr}',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    final settingProvider = Provider.of<SettingProvider>(
      context,
      listen: false,
    );
    final minCoins = settingProvider.minWithdrawalCoins;
    if (coins < minCoins) {
      final formattedMin = RevenueFormatters.formatCoins(minCoins);
      Get.snackbar(
        'Error'.tr,
        '${'Minimum withdrawal'.tr}: $formattedMin ${'coins'.tr}',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    // Check if bank account is added
    if (_bankAccount == null) {
      Get.snackbar(
        'Error'.tr,
        'Please add a bank account before requesting withdrawal'.tr,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    try {
      final userViewModel = Provider.of<UserViewModel>(context, listen: false);
      final token = userViewModel.userModel?.data.token;

      if (token == null || token.isEmpty) {
        Get.snackbar(
          'Error'.tr,
          'User not authenticated'.tr,
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
        return;
      }

      // Show loading
      Get.dialog(
        Center(child: CircularProgressIndicator()),
        barrierDismissible: false,
      );

      // Calculate amount (net payout after fee)
      final amount = _netAmount.round();
      final fee = _feeAmount.round();

      final response = await http.post(
        Uri.parse('${ApiEndPoints.BASE_URL}withdraw'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'coins': coins, 'amount': amount, 'fee': fee}),
      );

      // Close loading
      Get.back();

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (data['success'] == true) {
          Get.snackbar(
            'Success'.tr,
            data['message'] ?? 'Withdrawal request submitted successfully'.tr,
            snackPosition: SnackPosition.TOP,
            backgroundColor: Colors.green,
            colorText: Colors.white,
            duration: Duration(seconds: 3),
          );

          // Clear the input field
          _withdrawalController.clear();
          setState(() {
            _requestAmount = 0.0;
            _feeAmount = 0.0;
            _netAmount = 0.0;
          });

          // Refresh revenue data to update accumulated coins
          _fetchRevenueData();
        } else {
          Get.snackbar(
            'Error'.tr,
            data['message'] ?? 'Failed to submit withdrawal request'.tr,
            snackPosition: SnackPosition.TOP,
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
        }
      } else {
        Get.snackbar(
          'Error',
          data['message'] ?? 'Failed to submit withdrawal request',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    } catch (e) {
      Get.back(); // Close loading if open
      debugPrint('❌ Error requesting withdrawal: $e');
      Get.snackbar(
        'Error'.tr,
        'Failed to submit withdrawal request. Please try again.'.tr,
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  /// Show dialog to add or change bank account
  void _showBankAccountDialog() {
    final bankNameController = TextEditingController(
      text: _bankAccount?.bankName ?? '',
    );
    final accountNumberController = TextEditingController(
      text: _bankAccount?.accountNumber ?? '',
    );
    final holderNameController = TextEditingController(
      text: _bankAccount?.holderName ?? '',
    );

    Get.dialog(
      AlertDialog(
        insetPadding: EdgeInsets.symmetric(horizontal: 20.w),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12.r),
        ),
        content: Container(
          width: Get.width,
          padding: EdgeInsets.symmetric(horizontal: 0.w, vertical: 20.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title
              CustomText(
                text:
                    _bankAccount == null
                        ? 'Add Account'.tr
                        : 'Change Account'.tr,
                fontSize: FontConstants.font_18,
                weight: FontWeightConstants.bold,
                color: context.themed(Color(0xFF111726), Colors.white),
              ),
              SizedBox(height: 24.h),

              // Select Bank
              CustomText(
                text: 'Select Bank'.tr,
                fontSize: FontConstants.font_14,
                weight: FontWeightConstants.medium,
                color: context.themed(Color(0xFF111726), Colors.white),
              ),
              SizedBox(height: 8.h),
              _buildSimpleTextField(
                controller: bankNameController,
                hint: 'Select or enter bank name'.tr,
              ),
              SizedBox(height: 16.h),

              // Account Number
              CustomText(
                text: 'Account Number'.tr,
                fontSize: FontConstants.font_14,
                weight: FontWeightConstants.medium,
                color: context.themed(Color(0xFF111726), Colors.white),
              ),
              SizedBox(height: 8.h),
              _buildSimpleTextField(
                controller: accountNumberController,
                hint: 'Enter account number (no dashes)'.tr,
                keyboardType: TextInputType.number,
              ),
              SizedBox(height: 16.h),

              // Account Holder Name
              CustomText(
                text: 'Account Holder Name'.tr,
                fontSize: FontConstants.font_14,
                weight: FontWeightConstants.medium,
                color: context.themed(Color(0xFF111726), Colors.white),
              ),
              SizedBox(height: 8.h),
              _buildSimpleTextField(
                controller: holderNameController,
                hint: 'Enter account holder name'.tr,
              ),
              SizedBox(height: 24.h),

              // Buttons Row
              Row(
                children: [
                  // Cancel Button
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Get.back(),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        side: BorderSide(
                          color: context.borderThemeColor(Color(0xFFE5E7EB)),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      child: CustomText(
                        text: 'Cancel'.tr,
                        fontSize: FontConstants.font_14,
                        weight: FontWeightConstants.medium,
                        color: context.themed(
                          Color(0xFF374151),
                          Colors.white,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  // Save Button
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        final bankName = bankNameController.text.trim();
                        final accountNumber =
                            accountNumberController.text.trim();
                        final holderName = holderNameController.text.trim();

                        if (bankName.isEmpty) {
                          Get.snackbar(
                            'Error'.tr,
                            'Please enter bank name'.tr,
                            snackPosition: SnackPosition.TOP,
                            backgroundColor: Colors.orange,
                            colorText: Colors.white,
                          );
                          return;
                        }
                        if (accountNumber.isEmpty) {
                          Get.snackbar(
                            'Error'.tr,
                            'Please enter account number'.tr,
                            snackPosition: SnackPosition.TOP,
                            backgroundColor: Colors.orange,
                            colorText: Colors.white,
                          );
                          return;
                        }
                        if (holderName.isEmpty) {
                          Get.snackbar(
                            'Error'.tr,
                            'Please enter account holder name'.tr,
                            snackPosition: SnackPosition.TOP,
                            backgroundColor: Colors.orange,
                            colorText: Colors.white,
                          );
                          return;
                        }

                        Get.back(); // Close dialog
                        _addOrUpdateBankAccount(
                          bankName: bankName,
                          accountNumber: accountNumber,
                          holderName: holderName,
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF3B82F6),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      child: CustomText(
                        text: 'Save'.tr,
                        fontSize: FontConstants.font_14,
                        weight: FontWeightConstants.medium,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSimpleTextField({
    required TextEditingController controller,
    required String hint,
    TextInputType? keyboardType,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: context.borderThemeColor(Color(0xFFE5E7EB))),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        style: TextStyle(
          fontSize: 14.sp,
          color: context.themed(Color(0xFF111726), Colors.white),
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(fontSize: 14.sp, color: Color(0xFF9CA3AF)),
          contentPadding: EdgeInsets.symmetric(
            horizontal: 12.w,
            vertical: 12.h,
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    );
  }

  // Filter consultations based on date and status
  List<ConsultationHistoryItem> get _filteredConsultations {
    List<ConsultationHistoryItem> filtered = List.from(_consultationHistory);

    // Filter to only show consultations with reservedCoins > 0
    filtered = filtered.where((item) => item.reservedCoins > 0).toList();

    // Apply status filter
    if (_consultationStatusFilter != 'All') {
      filtered =
          filtered.where((item) {
            if (_consultationStatusFilter == 'Completed') {
              return item.qualifiesForActivityStats;
            } else if (_consultationStatusFilter == 'Pending') {
              return item.status.toLowerCase() == 'upcoming';
            } else if (_consultationStatusFilter == 'Cancelled') {
              final s = item.status.toLowerCase();
              return s == 'cancelled' || s == 'canceled';
            } else if (_consultationStatusFilter == 'No Show') {
              return item.isNoShow;
            }

            return true;
          }).toList();
    }

    // Apply date filters if set
    if (_consultationFromDate != null || _consultationToDate != null) {
      filtered =
          filtered.where((item) {
            DateTime itemDate;

            // Parse date, use today's date if empty or invalid
            if (item.date.isEmpty) {
              itemDate = DateTime.now();
            } else {
              try {
                itemDate = DateTime.parse(item.date);
              } catch (e) {
                debugPrint(
                  'Error parsing date: ${item.date}, using current date',
                );
                itemDate = DateTime.now();
              }
            }

            // Check from date
            if (_consultationFromDate != null) {
              final fromDateStart = DateTime(
                _consultationFromDate!.year,
                _consultationFromDate!.month,
                _consultationFromDate!.day,
              );
              if (itemDate.isBefore(fromDateStart)) {
                return false;
              }
            }

            // Check to date
            if (_consultationToDate != null) {
              final toDateEnd = DateTime(
                _consultationToDate!.year,
                _consultationToDate!.month,
                _consultationToDate!.day,
                23,
                59,
                59,
              );
              if (itemDate.isAfter(toDateEnd)) {
                return false;
              }
            }

            return true;
          }).toList();
    }

    return filtered;
  }

  // Filter withdrawals based on date and status
  List<WithdrawHistoryItem> get _filteredWithdrawals {
    List<WithdrawHistoryItem> filtered = List.from(_withdrawHistory);

    // Apply status filter
    if (_withdrawalStatusFilter != 'All') {
      filtered =
          filtered.where((item) {
            if (_withdrawalStatusFilter == 'Completed') {
              return item.isCompleted;
            } else if (_withdrawalStatusFilter == 'Processing') {
              return item.isPending;
            }
            return true;
          }).toList();
    }

    // Apply date filters if set
    if (_withdrawalFromDate != null || _withdrawalToDate != null) {
      filtered =
          filtered.where((item) {
            DateTime itemDate;

            // Parse date from createdAt
            try {
              final datePart = item.createdAt.split(' ')[0];
              itemDate = DateTime.parse(datePart);
            } catch (e) {
              debugPrint(
                'Error parsing date: ${item.createdAt}, using current date',
              );
              itemDate = DateTime.now();
            }

            // Check from date
            if (_withdrawalFromDate != null) {
              final fromDateStart = DateTime(
                _withdrawalFromDate!.year,
                _withdrawalFromDate!.month,
                _withdrawalFromDate!.day,
              );
              if (itemDate.isBefore(fromDateStart)) {
                return false;
              }
            }

            // Check to date
            if (_withdrawalToDate != null) {
              final toDateEnd = DateTime(
                _withdrawalToDate!.year,
                _withdrawalToDate!.month,
                _withdrawalToDate!.day,
                23,
                59,
                59,
              );
              if (itemDate.isAfter(toDateEnd)) {
                return false;
              }
            }

            return true;
          }).toList();
    }

    return filtered;
  }

  String get _periodTotalLabel => 'Period Total'.tr;

  String get _periodCountLabel =>
      _selectedTab == 0 ? 'Consultations'.tr : 'Withdrawals'.tr;

  String get _periodTotalValue {
    if (_selectedTab == 0) {
      final total = _filteredConsultations.fold<int>(
        0,
        (sum, item) => sum + item.reservedCoins,
      );
      return '${RevenueFormatters.formatCoins(total)} ${'Coins'.tr}';
    }

    final total = _filteredWithdrawals.fold<int>(
      0,
      (sum, item) => sum + item.netAmount,
    );
    return RevenueFormatters.formatSettlementKrw(total);
  }

  String get _periodCountValue {
    if (_selectedTab == 0) {
      return RevenueFormatters.formatCoins(_filteredConsultations.length);
    }
    return RevenueFormatters.formatCoins(_filteredWithdrawals.length);
  }

  num get _accumulatedKrw {
    final settingProvider = Provider.of<SettingProvider>(
      context,
      listen: false,
    );
    return settingProvider.calculateCoinValue(_accumulatedCoins);
  }

  @override
  void dispose() {
    _withdrawalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RootTabExitScope(
      child: Scaffold(
      appBar: customAppBar(
        title: 'Revenue Settlement'.tr,
        action: [Container()],
      ),
      bottomNavigationBar: ConsulerCustomBottomNav(2),
      body:
          _isLoading
              ? Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(
                    primaryColorConsulor,
                  ),
                ),
              )
              : RefreshIndicator(
                onRefresh: _fetchRevenueData,
                child: Container(
                  width: Get.width,
                  color: context.themed(
                    const Color(0xFFF9FAFB),
                    darkScaffoldColor,
                  ),
                  padding: EdgeInsets.all(16.w),
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        RevenueHeroSummaryCard(
                          accumulatedCoins: _accumulatedCoins,
                          accumulatedKrw: _accumulatedKrw,
                          thisMonthCoins: _thisMonthCoins,
                          withdrawableCoins: _withdrawableCoins,
                          pendingCoins: _lockedCoins,
                        ),
                        SizedBox(height: 16.h),
                        RevenueSecondaryStatCards(
                          lastMonthCoins: _lastMonthCoins,
                          averageSessionMinutes: _averageSessionMinutes,
                          totalConsultations: _totalConsultations,
                        ),
                        SizedBox(height: 16.h),
                        RevenueHistorySection(
                          selectedTab: _selectedTab,
                          onTabChanged: (index) {
                            setState(() {
                              _selectedTab = index;
                              _consultationCurrentPage = 1;
                              _withdrawalCurrentPage = 1;
                            });
                          },
                          consultationFromDate: _consultationFromDate,
                          consultationToDate: _consultationToDate,
                          withdrawalFromDate: _withdrawalFromDate,
                          withdrawalToDate: _withdrawalToDate,
                          onConsultationFromDateChanged: (date) {
                    setState(() {
                        _consultationFromDate = date;
                              _consultationCurrentPage = 1;
                    });
                  },
                          onConsultationToDateChanged: (date) {
                    setState(() {
                        _consultationToDate = date;
                              _consultationCurrentPage = 1;
                    });
                  },
                          onWithdrawalFromDateChanged: (date) {
              setState(() {
                              _withdrawalFromDate = date;
                              _withdrawalCurrentPage = 1;
              });
            },
                          onWithdrawalToDateChanged: (date) {
              setState(() {
                              _withdrawalToDate = date;
                              _withdrawalCurrentPage = 1;
              });
            },
                          consultationStatusFilter: _consultationStatusFilter,
                          withdrawalStatusFilter: _withdrawalStatusFilter,
                          onConsultationStatusChanged: (value) {
        setState(() {
                              _consultationStatusFilter = value;
          _consultationCurrentPage = 1;
        });
      },
                          onWithdrawalStatusChanged: (value) {
        setState(() {
                              _withdrawalStatusFilter = value;
                              _withdrawalCurrentPage = 1;
        });
      },
                          periodTotalLabel: _periodTotalLabel,
                          periodTotalValue: _periodTotalValue,
                          periodCountLabel: _periodCountLabel,
                          periodCountValue: _periodCountValue,
                          consultations: _filteredConsultations,
                          withdrawals: _filteredWithdrawals,
                          consultationCurrentPage: _consultationCurrentPage,
                          withdrawalCurrentPage: _withdrawalCurrentPage,
                          itemsPerPage: _itemsPerPage,
                          onConsultationPageChanged: (page) {
                            setState(() => _consultationCurrentPage = page);
                          },
                          onWithdrawalPageChanged: (page) {
                            setState(() => _withdrawalCurrentPage = page);
                          },
                        ),
                        SizedBox(height: 16.h),
                        RevenueWithdrawSection(
                          withdrawalController: _withdrawalController,
                          withdrawableCoins: _withdrawableCoins,
                          lockedCoins: _lockedCoins,
                          requestAmount: _requestAmount,
                          feeAmount: _feeAmount,
                          netAmount: _netAmount,
                          coinsError: _coinsError,
                          bankAccount: _bankAccount,
                          isLoadingBankAccount: _isLoadingBankAccount,
                          onRequestWithdrawal: _requestWithdrawal,
                          onChangeBankAccount: _showBankAccountDialog,
                          onAmountChanged: _calculateAmounts,
                        ),
                        SizedBox(height: 16.h),
                        const RevenueInfoCards(),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
