import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:deepinheart/Controller/Model/counselor_dashboard_model.dart';
import 'package:deepinheart/services/coupon_register_api_message.dart';
import 'package:flutter/foundation.dart';
import 'package:deepinheart/Controller/Model/coupon_banner_model.dart';
import 'package:deepinheart/Controller/Model/registered_coupon_model.dart';
import 'package:deepinheart/Controller/Model/hashtag_model.dart';
import 'package:deepinheart/Controller/Model/texnomy_model.dart';
import 'package:deepinheart/Controller/Model/time_slots_model.dart';
import 'package:deepinheart/services/time_slot_display_helper.dart';
import 'package:deepinheart/Controller/Model/services_model.dart';
import 'package:deepinheart/Controller/Viewmodel/api_client.dart';
import 'package:deepinheart/Controller/Viewmodel/counselor_appointment_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/favorite_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/loading_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/service_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/setting_provider.dart';
import 'package:deepinheart/Controller/locale_controller.dart';
import 'package:deepinheart/services/translation_helper.dart';
import 'package:deepinheart/services/translation_service.dart';
import 'package:deepinheart/services/counselor_waiting_alert_service.dart';
import 'package:deepinheart/widgets/emergency_notice_dialog.dart';
import 'package:deepinheart/main.dart';
import 'package:deepinheart/screens/auth/login_View.dart';
import 'package:deepinheart/screens/home/home_screen.dart';
import 'package:deepinheart/screens/mypage/coupons/my_coupons_screen.dart';
import 'package:deepinheart/screens_consoler/account/account_screen.dart';
import 'package:deepinheart/screens_consoler/dashboard_screen.dart';
import 'package:deepinheart/views/custom_text.dart';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
// import 'package:geolocator/geolocator.dart';

import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:deepinheart/config/api_endpoints.dart';

import 'package:deepinheart/views/prefrences.dart';
import 'package:deepinheart/views/ui_helpers.dart';

import '../Model/user_model.dart';

/// Parses API JSON; returns null if body is HTML or non-JSON (avoids FormatException).
Map<String, dynamic>? _parseApiJsonObject(String body) {
  final trimmed = body.trimLeft();
  if (trimmed.isEmpty) {
    return null;
  }
  if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) {
    return null;
  }
  try {
    final decoded = jsonDecode(body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    if (decoded is Map) {
      return Map<String, dynamic>.from(decoded);
    }
    return null;
  } catch (_) {
    return null;
  }
}

enum listNotificationEnums { service, event }

enum enumUserTypes { counselor, user }

class UserViewModel extends ChangeNotifier {
  //Position? myLocation;
  ApiClient apiClient = ApiClient();
  TexnomyData? texnomyData;
  List<TimeSlotData> timeSlots = [];
  List<HashTagData> hashTags = [];
  CounselorDashboardData? counselorDashboard;
  /// Protects optimistic card values from being overwritten by stale API data.
  int? _optimisticTodaySessionFloor;
  num? _optimisticDailyRevenueFloor;
  List<CouponBanner> couponBanners = [];
  List<Advertisement> advertisements = [];
  /// Banner IDs the current user has already used for a single-use promo recharge.
  List<int> usedAdvertisementIds = [];
  List<RegisteredCoupon> registeredCoupons = [];
  List<RegisteredCoupon> usedAndExpiredCoupons = [];
  List<RegisteredCoupon> _allRegisteredCoupons = [];
  final Set<int> _trackedBannerViewIds = {};

  var fcmToken;
  Future fetchFcmToken() async {
    try {
      final value = await FirebaseMessaging.instance.getToken();
      if (value != null && value.isNotEmpty) {
        fcmToken = value;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('⚠️ fetchFcmToken failed: $e');
    }
  }

  /// Refresh FCM token and upload to backend while the user stays logged in.
  Future<void> syncFcmTokenIfLoggedIn() async {
    try {
      final authToken = await getToken();
      if (authToken == null || authToken.isEmpty) return;

      final value = await FirebaseMessaging.instance.getToken();
      if (value == null ||
          value.isEmpty ||
          value == 'default-token' ||
          value.toLowerCase() == 'null') {
        return;
      }

      fcmToken = value;

      final response = await http.post(
        Uri.parse(ApiEndPoints.UPDATE_FCM_TOKEN),
        headers: {
          'Authorization': 'Bearer $authToken',
          'Accept': 'application/json',
        },
        body: {'fcm_token': value},
      );

      if (response.statusCode == 200) {
        debugPrint('✅ FCM token synced to backend');
      } else {
        debugPrint(
          '⚠️ FCM token sync failed: ${response.statusCode} ${response.body}',
        );
      }
    } catch (e) {
      debugPrint('⚠️ syncFcmTokenIfLoggedIn error: $e');
    }
  }

  UserModel? userModel;

  UserViewModel() {
    fetchFcmToken();
    FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      fcmToken = token;
      syncFcmTokenIfLoggedIn();
    });
    // determinePosition();
  }

  // Future<Position> determinePosition() async {
  //   bool serviceEnabled;
  //   LocationPermission permission;

  //   // Test if location services are enabled.
  //   serviceEnabled = await Geolocator.isLocationServiceEnabled();
  //   if (!serviceEnabled) {
  //     // Location services are not enabled don't continue
  //     // accessing the position and request users of the
  //     // App to enable the location services.
  //     return Future.error('Location services are disabled.');
  //   }

  //   permission = await Geolocator.checkPermission();
  //   if (permission == LocationPermission.denied) {
  //     permission = await Geolocator.requestPermission();
  //     if (permission == LocationPermission.denied) {
  //       // Permissions are denied, next time you could try
  //       // requesting permissions again (this is also where
  //       // Android's shouldShowRequestPermissionRationale
  //       // returned true. According to Android guidelines
  //       // your App should show an explanatory UI now.
  //       return Future.error('Location permissions are denied');
  //     }
  //   }

  //   if (permission == LocationPermission.deniedForever) {
  //     // Permissions are denied forever, handle appropriately.
  //     return Future.error(
  //       'Location permissions are permanently denied, we cannot request permissions.',
  //     );
  //   }

  //   // When we reach here, permissions are granted and we can
  //   // continue accessing the position of the device.

  //   myLocation = await Geolocator.getCurrentPosition();
  //   return myLocation!;
  // }

  clearUserModel() async {
    await logoutApi();
    await _clearLocalSessionAndGoToSignIn();
  }

  /// Clears local auth state and opens sign-in (skips logout API).
  Future<void> _clearLocalSessionAndGoToSignIn() async {
    userModel = null;
    counselorDashboard = null;
    _optimisticTodaySessionFloor = null;
    _optimisticDailyRevenueFloor = null;

    try {
      final favoriteProvider = Get.find<FavoriteProvider>();
      favoriteProvider.clearFavorites();
    } catch (e) {
      print('Error clearing favorites: $e');
    }

    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove('remember_me');
    await prefs.remove('saved_email');
    await prefs.remove('saved_password');
    await prefs.remove('saved_is_regular_user');
    await prefs.remove('user_token');

    notifyListeners();
    CounselorWaitingAlertService.stopListening();
    Get.offAll(SignInScreen());
  }

  /// Membership withdrawal — password for email users, confirm for social users.
  /// On success the caller should close UI, then call [finalizeAccountWithdrawal].
  Future<Map<String, dynamic>> withdrawMembership({
    required String password,
    bool confirm = true,
  }) async {
    try {
      String? token;
      if (userModel != null && userModel!.data.token.isNotEmpty) {
        token = userModel!.data.token;
      } else {
        final prefs = await SharedPreferences.getInstance();
        token = prefs.getString('user_token');
      }

      if (token == null || token.isEmpty) {
        return {
          'success': false,
          'message':
              'No authentication token available. Please login again.'.tr,
        };
      }

      final body = <String, dynamic>{
        'confirm': confirm,
        if (password.trim().isNotEmpty) 'password': password,
      };

      final response = await http.post(
        Uri.parse(ApiEndPoints.WITHDRAW_ACCOUNT),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );

      final decoded =
          response.body.isNotEmpty
              ? jsonDecode(response.body) as Map<String, dynamic>
              : <String, dynamic>{};
      final message =
          decoded['message'] ??
          'Failed to delete account. Please try again.'.tr;

      if (response.statusCode == 200 &&
          (decoded['success'] == true || decoded['success'] == 1)) {
        return {'success': true, 'message': message.toString()};
      }

      return {'success': false, 'message': message};
    } catch (e) {
      print('Error withdrawing account: $e');
      return {
        'success': false,
        'message': 'Failed to delete account. Please try again.'.tr,
      };
    }
  }

  bool get isSocialAccount {
    final social = userModel?.data.socialType.trim() ?? '';
    return social.isNotEmpty;
  }

  /// Clears local session after a successful [withdrawMembership].
  Future<void> finalizeAccountWithdrawal() =>
      _clearLocalSessionAndGoToSignIn();

  Future logoutApi() async {
    var headers = {'Authorization': 'Bearer ${userModel!.data.token}'};
    var request = http.Request(
      'POST',
      Uri.parse('${ApiEndPoints.BASE_URL}logout'),
    );

    request.headers.addAll(headers);

    http.StreamedResponse response = await request.send();
    var data = await response.stream.bytesToString();
    print(data.toString() + "<<<<<");

    if (response.statusCode == 200) {
    } else {
      print(response.reasonPhrase);
    }
  }

  Future loadSharedPrefs() async {
    SharedPref pref = new SharedPref();
    var prefs = await SharedPreferences.getInstance();

    var docId = prefs.getString("docid");

    try {
      notifyListeners();
    } catch (e) {
      print(e.toString() + ":::::");
      // do something
    }
  }

  Future<void> sendPush({var token, var title, body, var payload}) async {
    var params = {
      "to": token,
      "notification": {"title": title, "body": body, "sound": "default"},
      "data": payload,
    };
    var response = await http.post(
      Uri.parse("https://fcm.googleapis.com/fcm/send"),
      headers: {
        "Authorization":
            "key= AAAABKlPjoI:APA91bHgT4disWVDjiYfv3qrGl0VRYFOKgY5eiyOnwCvy-YOLO1wQZB4EMTXgxJ2-xp4-2hbnZofXPg1S95Am21ctqCqJyaXuBnea6aWaBZq2Ylv_GE33EmG2RX0Lhh8SakmH13EJGKW",
        "Content-Type": "application/json",
      },
      body: json.encode(params),
    );

    if (response.statusCode == 200) {
      Map<String, dynamic> map = json.decode(response.body);
      print("fcm.google: " + map.toString());
    } else {
      Map<String, dynamic> error = jsonDecode(response.body);
      print("fcm.google: " + error.toString());
    }
  }

  Future<UserModel?> fetchUserProfile({
    context,
    userid,
    token,
    required bool isMyProfile,
  }) async {
    var headers = {'Authorization': 'Bearer $token'};
    var request = http.Request(
      'GET',
      Uri.parse(ApiEndPoints.BASE_URL + 'user/profile/get/$userid'),
    );

    request.headers.addAll(headers);

    http.StreamedResponse response = await request.send();
    if (isMyProfile) {
      await userDataHandling(response, context, isLogin: false, token: token);
    } else {
      if (response.statusCode == 200) {
        print(request.url.toString() + "+++" + token);
        var data = await response.stream.bytesToString();

        var data1 = jsonDecode(data);
        print("_____" + data.toString());
        UserModel userModel = UserModel.fromJson(data1);

        return userModel;
      } else {
        print(response.reasonPhrase);
      }
    }
  }

  Future updateUserAccount(context) async {
    var headers = {'Authorization': 'Bearer ${userModel!.data.token}'};
    var request = http.MultipartRequest(
      'POST',
      Uri.parse(ApiEndPoints.BASE_URL + 'user/verified/update'),
    );
    request.fields.addAll({'email': userModel!.data.email});

    request.headers.addAll(headers);

    http.StreamedResponse response = await request.send();

    await userDataHandling(response, context, isLogin: true, isupdate: true);
  }

  Future socialLogin(context, payload) async {
    var headers = {'Content-Type': 'application/json'};
    var request = http.Request('POST', Uri.parse(ApiEndPoints.SOCIALLOGIN));
    request.body = json.encode(payload);
    request.headers.addAll(headers);

    http.StreamedResponse response = await request.send();

    await userDataHandling(response, context, isLogin: true);
  }

  Future<bool> userDataHandling(
    http.StreamedResponse response,
    BuildContext context, {
    required bool isLogin,
    bool isRegister = false,
    /// After counselor signup, open Account Settings → Document tab.
    bool openDocumentsAfterRegister = false,
    isupdate,
    token,
  }) async {
    var data = await response.stream.bytesToString();
    print(data.toString());
    // callCommonApis(context);

    if (response.statusCode == 200) {
      // Parse the JSON response
      print(data);
      var data1 = jsonDecode(data);
      // Update user data model with parsed data
      if (isupdate == null) {
        userModel = UserModel.fromJson(data1);
        if (token != null) {
          userModel!.data.token = token;
        }
        // Save user data in shared preferences
        SharedPref pref =
            new SharedPref(); // Might be a custom class for shared preferences
        var prefs = await SharedPreferences.getInstance();
        prefs.setString("id", userModel!.data.id.toString());
        prefs.setString("token", userModel!.data.token.toString());

        prefs.setBool("islogin", true);
      } else {
        if (token != null) {
          userModel!.data.token = token;
        }
      }
      print(data.toString());
      if (isRegister) {
        UIHelper.showBottomFlash(
          context,
          message: "Registration successful".tr,
          title: "",
          isError: false,
        );
      }
      callCommonApis(context);
      // Ensure backend has a fresh FCM token for killed-app pushes.
      unawaited(syncFcmTokenIfLoggedIn());
      if (userModel!.data.role == enumUserTypes.counselor.name) {
        CounselorWaitingAlertService.startListeningForCounselor(
          userModel!.data.id,
        );
        await callConsulerApis();
        if (isRegister && openDocumentsAfterRegister) {
          Get.offAll(
            () => const AccountScreen(initialTabIndex: 2),
            transition: Transition.noTransition,
          );
        } else {
          Get.to(DashboardScreen());
        }
      } else {
        await callUserApis();
        // Initialize favorites for regular users
        try {
          final favoriteProvider = Get.find<FavoriteProvider>();
          await favoriteProvider.initializeFavorites();
        } catch (e) {
          print('Error initializing favorites: $e');
        }
        CounselorWaitingAlertService.startListening(userModel!.data.id);
        Get.to(HomeScreen());
      }

      // Check and show medium priority emergency announcements after login
      if (isLogin && context.mounted) {
        try {
          final settingProvider = Provider.of<SettingProvider>(
            context,
            listen: false,
          );
          final activeAnnouncements =
              settingProvider.activeEmergencyAnnouncements;
          if (activeAnnouncements.isNotEmpty) {
            // Show medium priority announcements after login
            await Future.delayed(Duration(milliseconds: 500));
            if (context.mounted) {
              EmergencyNoticeDialog.checkAndShowMediumPriority(
                context,
                activeAnnouncements,
              );
            }
          }
        } catch (e) {
          print('Error checking medium priority announcements: $e');
        }
      }

      // if (userModel!.data.user_verified == false) {
      //   //   Get.to(OtpVerificationScreen(email: userModel!.data.email));
      // } else {
      //   // await callApis();
      //   // Get.offAll(HomeScreen());
      // }

      // Potentially update user token in FirebaseFirestore (implementation might be elsewhere)
      // updateTokenFirestore(username, firebasePayload);

      // // Navigate to the Home Screen
      // Get.offAll(HomeScreen());

      // Notify listeners (potentially the UI) about successful login
      notifyListeners();
      context.read<LoadingProvider>().hideLoading();
      return true;
    } else {
      // Handle unsuccessful login (status code not 200)

      // Parse the error response (assumed to be JSON)
      var data1 = jsonDecode(data);
      var message = parseApiResponse(
        data1['message'],
      ); // Extract the error message

      // Show an alert dialog with the error message (assuming UIHelper is a helper class for UI interactions)
      if (message == "User not verified.") {
        context.read<LoadingProvider>().hideLoading();

        return false;
      }
      // TranslationService translationService = translationService;
      // String translatedMessage = await translationService.translate(message);
      String error = await TranslationHelper.translateError(message);
      print("error: $error");
      UIHelper.showBottomFlash(
        context,
        title: isLogin ? "Login Error" : "Register Error",
        message: error,
        isError: true,
      );
      context.read<LoadingProvider>().hideLoading();
      return false;
    }
  }

  Future callConsulerApis() async {
    print("##########");
    callConsulerDashboardData();
  }

  // load consuler dashboard data
  Future callConsulerDashboardData() async {
    try {
      var headers = {'Authorization': 'Bearer ${userModel!.data.token}'};

      var request = http.Request(
        'GET',
        Uri.parse(ApiEndPoints.COUNSELOR_DASHBOARD),
      );

      request.headers.addAll(headers);

      http.StreamedResponse response = await request.send();

      if (response.statusCode == 200) {
        String responseBody = await response.stream.bytesToString();
        print('Counselor Dashboard Response: $responseBody');

        Map<String, dynamic> jsonResponse = json.decode(responseBody);
        CounselorDashboardModel dashboardModel =
            CounselorDashboardModel.fromJson(jsonResponse);

        if (dashboardModel.success) {
          counselorDashboard = _mergeDashboardWithOptimisticFloors(
            dashboardModel.data,
          );
          notifyListeners();
          print('Dashboard Data Loaded Successfully');
        } else {
          print('Error: ${dashboardModel.message}');
        }
      } else {
        print('Error: ${response.reasonPhrase}');
      }
    } catch (e) {
      print('Exception in callConsulerDashboardData: $e');
    }
  }

  CounselorDashboardData _mergeDashboardWithOptimisticFloors(
    CounselorDashboardData apiData,
  ) {
    final sessionFloor = _optimisticTodaySessionFloor;
    final revenueFloor = _optimisticDailyRevenueFloor;

    if (sessionFloor == null && revenueFloor == null) {
      return apiData;
    }

    final mergedSessions =
        sessionFloor != null && apiData.todaySession < sessionFloor
            ? sessionFloor
            : apiData.todaySession;
    final mergedDaily =
        revenueFloor != null && apiData.revenue.daily < revenueFloor
            ? revenueFloor
            : apiData.revenue.daily;

    final serverCaughtUp =
        (sessionFloor == null || apiData.todaySession >= sessionFloor) &&
        (revenueFloor == null || apiData.revenue.daily >= revenueFloor);

    if (serverCaughtUp) {
      _optimisticTodaySessionFloor = null;
      _optimisticDailyRevenueFloor = null;
      return apiData;
    }

    // Keep optimistic session time if API sessions are still behind.
    final keepOptimisticTime =
        sessionFloor != null &&
        apiData.todaySession < sessionFloor &&
        counselorDashboard != null;

    return apiData.copyWith(
      todaySession: mergedSessions,
      todaySessionTime:
          keepOptimisticTime
              ? counselorDashboard!.todaySessionTime
              : apiData.todaySessionTime,
      weeklySession:
          sessionFloor != null && apiData.weeklySession < mergedSessions
              ? mergedSessions
              : apiData.weeklySession,
      revenue: apiData.revenue.copyWith(daily: mergedDaily),
    );
  }

  /// Instantly bump dashboard cards after a real consultation ends.
  /// Background API refresh later reconciles; floors prevent stale downgrades.
  void applyOptimisticSessionEnd({
    required Duration duration,
    required num coinsUsed,
    required num coinPricePerUnit,
    bool sessionConnected = true,
  }) {
    if (!sessionConnected) return;
    if (duration.inSeconds < 20) return;

    final current =
        counselorDashboard ??
        CounselorDashboardData(
          todaySession: 0,
          todaySessionTime: '0 hrs 0 mins',
          weeklySession: 0,
          revenue: RevenueData(
            daily: 0,
            weekly: 0,
            monthly: 0,
            dailyVsYesterday: 0,
            weeklyVsLastWeek: 0,
            monthlyVsLastMonth: 0,
          ),
          rating: 0,
          rating_count: 0,
        );

    final addedMinutes = (duration.inSeconds / 60).ceil().clamp(1, 24 * 60);
    final existingMinutes = CounselorDashboardData.parseSessionTimeToMinutes(
      current.todaySessionTime,
    );
    final newTodaySessions = current.todaySession + 1;
    final newWeeklySessions = current.weeklySession + 1;
    final safeCoins = coinsUsed > 0 ? coinsUsed : 0;
    final revenueWon =
        safeCoins > 0 && coinPricePerUnit > 0
            ? safeCoins * coinPricePerUnit
            : 0;

    // Infer yesterday baseline from existing % so we can refresh daily %.
    num yesterdayBaseline = 0;
    if (current.revenue.dailyVsYesterday == 100 && current.revenue.daily > 0) {
      yesterdayBaseline = 0;
    } else if (current.revenue.dailyVsYesterday != 0) {
      final pct = current.revenue.dailyVsYesterday;
      // daily = yesterday * (1 + pct/100) => yesterday = daily / (1 + pct/100)
      final denom = 1 + (pct / 100);
      if (denom != 0) {
        yesterdayBaseline = current.revenue.daily / denom;
      }
    }

    final newDaily = current.revenue.daily + revenueWon;
    final newWeekly = current.revenue.weekly + revenueWon;
    final newMonthly = current.revenue.monthly + revenueWon;

    num newDailyPct;
    if (yesterdayBaseline <= 0) {
      newDailyPct = newDaily > 0 ? 100 : 0;
    } else {
      newDailyPct = ((newDaily - yesterdayBaseline) / yesterdayBaseline) * 100;
    }

    counselorDashboard = current.copyWith(
      todaySession: newTodaySessions,
      weeklySession: newWeeklySessions,
      todaySessionTime: CounselorDashboardData.formatSessionTimeFromMinutes(
        existingMinutes + addedMinutes,
      ),
      revenue: current.revenue.copyWith(
        daily: newDaily,
        weekly: newWeekly,
        monthly: newMonthly,
        dailyVsYesterday: num.parse(newDailyPct.toStringAsFixed(0)),
      ),
    );

    _optimisticTodaySessionFloor = newTodaySessions;
    if (revenueWon > 0) {
      _optimisticDailyRevenueFloor = newDaily;
    }

    notifyListeners();
    debugPrint(
      'Optimistic dashboard: sessions=$newTodaySessions '
      'time=${counselorDashboard!.todaySessionTime} '
      'dailyRevenue=$newDaily (+$revenueWon)',
    );
  }

  /// Reload counselor home appointments + stats after a session ends.
  /// Appointments first (Reservation list), then dashboard cards.
  /// When [scheduleRetries] is true, re-fetches after short delays so
  /// backend settlement (often user-side complete-appointment) can land.
  Future<void> refreshCounselorHomeAfterConsultation({
    bool scheduleRetries = true,
  }) async {
    await _refreshCounselorHomeOnce();

    if (!scheduleRetries) return;

    Future<void>.delayed(const Duration(milliseconds: 1500), () {
      _refreshCounselorHomeOnce();
    });
    Future<void>.delayed(const Duration(seconds: 4), () {
      _refreshCounselorHomeOnce();
    });
  }

  Future<void> _refreshCounselorHomeOnce() async {
    final context = navigatorKey.currentContext;
    if (context != null) {
      try {
        await context
            .read<CounselorAppointmentProvider>()
            .fetchAppointmentsSilently(context);
      } catch (e) {
        debugPrint('refreshCounselorHome appointments: $e');
      }
    }
    await callConsulerDashboardData();
  }

  Future callUserApis() async {
    print("##########");
    navigatorKey.currentContext!.read<ServiceProvider>().pullRefresh();
    await fetchBannersAndCoupons();
  }

  Future fetchBannersAndCoupons() async {
    try {
      String? token = await getToken();
      if (token == null || token.isEmpty) {
        print('No token available for banners API');
        return;
      }

      var headers = {'Authorization': 'Bearer $token'};
      var request = http.Request('GET', Uri.parse(ApiEndPoints.BANNERS));

      request.headers.addAll(headers);

      http.StreamedResponse response = await request.send();

      if (response.statusCode == 200) {
        var data = await response.stream.bytesToString();
        var jsonData = jsonDecode(data);
        print('Banners API Response: $data');

        if (jsonData['success'] == true && jsonData['data'] != null) {
          final raw = jsonData['data'] as Map<String, dynamic>;
          var couponBannerData = CouponBannerData.fromJson(raw);
          couponBanners = couponBannerData.couponBanners;
          advertisements = couponBannerData.advertisements;
          final used = raw['used_advertisement_ids'];
          if (used is List) {
            usedAdvertisementIds =
                used
                    .map((e) => int.tryParse('$e') ?? 0)
                    .where((id) => id > 0)
                    .toList();
          } else {
            usedAdvertisementIds = [];
          }
          notifyListeners();
        }
      } else {
        print('Banners API Error: ${response.reasonPhrase}');
      }
    } catch (e) {
      print('Exception in fetchBannersAndCoupons: $e');
    }
  }

  Future<void> trackBannerView(int bannerId) async {
    if (bannerId <= 0 || !_trackedBannerViewIds.add(bannerId)) {
      return;
    }

    try {
      final token = await getToken();
      if (token == null || token.isEmpty) return;

      await http.post(
        Uri.parse(ApiEndPoints.bannerTrackView(bannerId)),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
    } catch (e) {
      print('Exception in trackBannerView: $e');
    }
  }

  Future<void> trackBannerClick(int bannerId) async {
    if (bannerId <= 0) return;

    try {
      final token = await getToken();
      if (token == null || token.isEmpty) return;

      await http.post(
        Uri.parse(ApiEndPoints.bannerTrackClick(bannerId)),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );
    } catch (e) {
      print('Exception in trackBannerClick: $e');
    }
  }

  static const Set<String> _fortuneLegacyExposureLocations = {
    'troat',
    'fortune_telling',
  };

  /// Section slug (`fortune` / `counseling`) for a category from taxonomy data.
  String? sectionSlugForCategoryId(int categoryId) {
    final data = texnomyData;
    if (data == null) return null;
    if (data.fortune.categories.any((c) => c.id == categoryId)) {
      return 'fortune';
    }
    if (data.counseling.categories.any((c) => c.id == categoryId)) {
      return 'counseling';
    }
    return null;
  }

  bool _advertisementMatchesExposure(
    Advertisement a, {
    required bool includeHome,
    String? sectionSlug,
    int? categoryId,
  }) {
    if (!a.status) return false;
    final loc = a.exposureLocation.toLowerCase().trim();
    if (loc == 'all') return true;
    if (includeHome && loc == 'home') return true;

    if (categoryId != null && loc == 'category_$categoryId') {
      return true;
    }

    if (sectionSlug != null && sectionSlug.isNotEmpty) {
      final s = sectionSlug.toLowerCase().trim();
      if (loc == s) return true;
      if (s == 'fortune' && _fortuneLegacyExposureLocations.contains(loc)) {
        return true;
      }
    }

    return false;
  }

  /// Active ads for a home tab (`fortune` / `counseling`). Respects [Advertisement.status].
  ///
  /// `exposure_location`: `all`, `home`, section slug, legacy fortune aliases.
  List<Advertisement> _advertisementsMatchingSection(String section) {
    final s = section.toLowerCase().trim();
    return advertisements
        .where(
          (a) => _advertisementMatchesExposure(
            a,
            includeHome: true,
            sectionSlug: s,
          ),
        )
        .toList();
  }

  /// Category detail screens: `all`, `category_{id}`, section slug (not `home`-only).
  List<Advertisement> _advertisementsMatchingCategory({
    required int categoryId,
    required String sectionSlug,
  }) {
    final s = sectionSlug.toLowerCase().trim();
    return advertisements
        .where(
          (a) => _advertisementMatchesExposure(
            a,
            includeHome: false,
            sectionSlug: s,
            categoryId: categoryId,
          ),
        )
        .toList();
  }

  List<Advertisement> advertisementsForSection(String section) {
    return _advertisementsMatchingSection(section);
  }

  List<Advertisement> advertisementsForCategory({
    required int categoryId,
    String? sectionSlug,
  }) {
    final slug =
        sectionSlug ??
        sectionSlugForCategoryId(categoryId) ??
        '';
    if (slug.isEmpty) return [];
    return _advertisementsMatchingCategory(
      categoryId: categoryId,
      sectionSlug: slug,
    );
  }

  /// Inline strip banners (excludes popup and slide types).
  List<Advertisement> advertisementsStripForSection(String section) {
    return _advertisementsMatchingSection(section)
        .where((a) => !a.isPopup && !a.isSlide)
        .toList();
  }

  List<Advertisement> advertisementsStripForCategory({
    required int categoryId,
    String? sectionSlug,
  }) {
    return advertisementsForCategory(
          categoryId: categoryId,
          sectionSlug: sectionSlug,
        )
        .where((a) => !a.isPopup && !a.isSlide)
        .toList();
  }

  /// Horizontal carousel slide banners for a home tab section.
  List<Advertisement> advertisementsSlideForSection(String section) {
    return _advertisementsMatchingSection(section)
        .where((a) => a.isSlide)
        .toList();
  }

  /// Horizontal carousel slide banners for a category detail screen.
  List<Advertisement> advertisementsSlideForCategory({
    required int categoryId,
    String? sectionSlug,
  }) {
    return advertisementsForCategory(
          categoryId: categoryId,
          sectionSlug: sectionSlug,
        )
        .where((a) => a.isSlide)
        .toList();
  }

  /// Popup banners for modal display on section screens.
  List<Advertisement> advertisementsPopupForSection(String section) {
    return _advertisementsMatchingSection(section)
        .where((a) => a.isPopup)
        .toList();
  }

  List<Advertisement> advertisementsPopupForCategory({
    required int categoryId,
    String? sectionSlug,
  }) {
    return advertisementsForCategory(
          categoryId: categoryId,
          sectionSlug: sectionSlug,
        )
        .where((a) => a.isPopup)
        .toList();
  }

  /// Whether the user has this coupon in the **Available** tab (unused, not expired).
  bool userHasAvailableRegistrationForCouponBanner(int couponBannerId) {
    if (couponBannerId <= 0) {
      return false;
    }
    for (final r in registeredCoupons) {
      if (r.couponBanner.id == couponBannerId) {
        return true;
      }
    }
    return false;
  }

  /// Whether the user already has a [RegisterCoupon] row for this banner (any tab).
  bool userHasRegistrationForCouponBanner(int couponBannerId) {
    if (couponBannerId <= 0) {
      return true;
    }
    if (userHasAvailableRegistrationForCouponBanner(couponBannerId)) {
      return true;
    }
    for (final r in usedAndExpiredCoupons) {
      if (r.couponBanner.id == couponBannerId) {
        return true;
      }
    }
    return false;
  }

  /// Issued coupons from [fetchBannersAndCoupons] that are not yet saved to the wallet.
  List<CouponBanner> publicCouponsNotYetInWallet() {
    return couponBanners
        .where(
          (b) =>
              b.id > 0 &&
              !b.isExpired &&
              !userHasRegistrationForCouponBanner(b.id),
        )
        .toList();
  }

  String parseApiResponse(dynamic response) {
    if (response is String) {
      // If the response is a simple string message
      return response;
    } else if (response is Map<String, dynamic>) {
      // If the response is a JSON object (likely validation errors)
      List<String> messages = [];
      print(response.toString() + "_____");

      // Iterate through each key (username, email, etc.) and concatenate error messages
      response.entries.forEach((element) {
        messages.add(
          element.value.toString().replaceAll('[', '').replaceAll(']', ''),
        );
      });
      // response.forEach((key, value) {
      //   if (value is List<String>) {
      //     messages.add('${key.capitalize}: ${value.join(", ")}');
      //   }
      // });

      // Return concatenated messages
      return messages.join("\n");
    } else {
      // Handle any other unexpected response types here
      return "Unexpected response format";
    }
  }

  // Future registerUser(context, payload) async {
  //   var headers = {'Content-Type': 'application/json'};
  //   var request = http.Request(
  //     'POST',
  //     Uri.parse(ApiEndPoints.BASE_URL + "user/register"),
  //   );
  //   request.body = json.encode(payload);
  //   request.headers.addAll(headers);

  //   http.StreamedResponse response = await request.send();

  //   await userDataHandling(response, context, isLogin: false);
  // }

  Future sendOtpEmail(context, code) async {
    var headers = {'Authorization': 'Bearer ${userModel!.data.token}'};
    var request = http.MultipartRequest(
      'POST',
      Uri.parse(ApiEndPoints.BASE_URL + 'send/verification/code'),
    );
    request.fields.addAll({'email': userModel!.data.email, 'code': code});

    request.headers.addAll(headers);
    print(request.fields.toString());

    http.StreamedResponse response = await request.send();
    var data = await response.stream.bytesToString();

    if (response.statusCode == 200) {
      var data1 = jsonDecode(data);
      print(data.toString());
    } else {
      var data1 = jsonDecode(data);
      print(data.toString());
      var message = parseApiResponse(data1['message']);
      UIHelper.showBottomFlash(
        context,
        title: "Error",
        message: message,
        isError: true,
      );
    }
  }

  Future fetchTimeSlots() async {
    Map<String, dynamic> response = await apiClient.request(
      url: ApiEndPoints.BASE_URL + "time-slots",
      method: 'GET',
      //  headers: {'Authorization': 'Bearer ${userModel!.data.token}'},
    );
    if (response['success'] == true) {
      print("*****" + response['data'].toString());
      timeSlots = List<TimeSlotData>.from(
        response['data'].map((x) => TimeSlotData.fromJson(x)),
      );
      for (final group in timeSlots) {
        group.slots = sortCounselorSlots(group.slots);
      }
      timeSlots = sortCounselorPeriodGroups(timeSlots);
      notifyListeners();
    } else {
      print(response['message']);
    }
  }

  Future calStarterApiWihoutToken() async {
    await fetchtaxonomie();
    await fetchTimeSlots();
    // fetchHashTags();
  }

  // Fetch services data for a specific section
  Future<ServiceModel?> fetchServicesData({
    required int sectionId,
    String? counsler_id,
  }) async {
    ServiceModel? servicesData;
    String url = "";
    if (counsler_id != null) {
      url =
          ApiEndPoints.BASE_URL +
          "services?section_id=$sectionId&counselor_id=$counsler_id&lang=${LocalizationService.getApiLanguageCode()}";
    } else {
      url = ApiEndPoints.BASE_URL + "services?section_id=$sectionId";
    }

    try {
      Map<String, dynamic> response = await apiClient.request(
        url: url,
        method: 'GET',
        headers: {'Authorization': 'Bearer ${userModel!.data.token}'},
      );

      if (response['success'] == true) {
        servicesData = ServiceModel.fromJson(response['data']);

        // Assign translated names to all items in taxonomies
        final List<Future<void>> translationFutures = [];
        final List<Future<void>> translationCategoryFutures = [];

        // for (var taxonomy in servicesData.taxonomies) {
        //   for (var item in taxonomy.items) {
        //     translationFutures.add(
        //       item.getTranslatedName().then((translatedName) {
        //         print("translatedName: $translatedName");
        //         item.nameTranslated = translatedName;
        //       }),
        //     );
        //   }
        // }
        // for (var category in servicesData.categories) {
        // translationCategoryFutures.add(
        //   category.getTranslatedName().then((translatedName) {
        //     print("translatedName: $translatedName");
        //    // category.nameTranslated = translatedName;
        //   }),
        // );
        // }

        // Wait for all translations to complete
        // await Future.wait(translationFutures);
        // await Future.wait(translationCategoryFutures);

        print("Services data fetched successfully");
        return servicesData;
      } else {
        print('API returned success: false');
        print('Error message: ${response['message']}');
      }
    } catch (e) {
      print('Error fetching services data: $e');
      print('Error type: ${e.runtimeType}');
      if (e is Exception) {
        print('Exception details: ${e.toString()}');
      }
      setLoading(false);
    }
    return servicesData;
  }

  // Clear services data
  void clearServicesData() {
    //servicesData = null;
    notifyListeners();
  }

  Future fetchHashTags() async {
    Map<String, dynamic> response = await apiClient.request(
      url: ApiEndPoints.BASE_URL + "hashtags",
      method: 'GET',
      headers: {'Authorization': 'Bearer ${userModel!.data.token}'},
    );
    if (response['success'] == true) {
      hashTags = List<HashTagData>.from(
        response['data'].map((x) => HashTagData.fromJson(x)),
      );
      notifyListeners();
    } else {
      print(response['message']);
    }
  }

  //add hash tage api
  Future addHashTag(payload) async {
    setLoading(true);
    try {
      final response = await apiClient.request(
        url: ApiEndPoints.BASE_URL + 'hashtag-store',
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${userModel!.data.token}',
          'Accept-Language': LocalizationService.getApiLanguageCode(),
        },
        body: payload,
      );
      setLoading(false);

      return response;
    } catch (e) {
      setLoading(false);

      print('Error adding hashtag: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> deleteHashTag(int id) async {
    if (id <= 0) return null;

    setLoading(true);
    try {
      final response = await apiClient.request(
        url: '${ApiEndPoints.BASE_URL}hashtag-delete/$id',
        method: 'DELETE',
        headers: {'Authorization': 'Bearer ${userModel!.data.token}'},
      );
      setLoading(false);
      return response;
    } catch (e) {
      setLoading(false);
      print('Error deleting hashtag: $e');
      return null;
    }
  }

  Future fetchtaxonomie() async {
    Map<String, dynamic> response = await apiClient.request(
      url:
          ApiEndPoints.BASE_URL +
          "taxonomie?lang=${LocalizationService.getApiLanguageCode()}",
      method: 'GET',
      //  headers: {'Authorization': ApiEndPoints.SecretKey},
    );

    if (response['success'] == true) {
      print(response['data']['counseling'].toString());
      texnomyData = TexnomyData.fromJson(response['data']);
      notifyListeners();
      print(
        "Taxonomie fetched successfully" + texnomyData!.toJson().toString(),
      );
    } else {}
  }

  // Register user method using multipart request
  Future<Map<String, dynamic>> registerUserWithAPI({
    required BuildContext context,
    required String name,
    required String nickName,
    required String role, // 'user' or 'counselor'
    required String email,
    required String phone,
    required String password,
    required String passwordConfirmation,
    String? documentPath,
    List<int>? category_id,
    List<int>? taxonomie_id,
    String? countryCode,
    String? countryIso2,
    String? verificationToken, // Bootpay identity token (Korea, admin ON)
    bool openDocumentsAfterRegister = false,
  }) async {
    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiEndPoints.BASE_URL + "register"),
      );

      // API validates phone as numeric — send digits only (E.164 without '+').
      final phoneDigits = phone.replaceAll(RegExp(r'\D'), '');

      // Add form fields
      request.fields.addAll({
        'name': name,
        'nick_name': nickName,
        'role': role,
        'email': email,
        'phone': phoneDigits,
        'fcm_token': fcmToken ?? "default-token",
        'password': password,
        'password_confirmation': passwordConfirmation,
      });
      if (countryCode != null && countryCode.isNotEmpty) {
        request.fields['country_code'] =
            countryCode.replaceAll(RegExp(r'\D'), '');
      }
      if (countryIso2 != null && countryIso2.isNotEmpty) {
        request.fields['country_iso2'] = countryIso2;
      }
      if (verificationToken != null && verificationToken.isNotEmpty) {
        request.fields['verification_token'] = verificationToken;
      }

      // Add specialties if provided (for counselors)
      if (category_id != null && category_id.isNotEmpty) {
        for (int i = 0; i < category_id.length; i++) {
          request.fields['category_id[$i]'] = category_id[i].toString();
        }
      }
      if (taxonomie_id != null && taxonomie_id.isNotEmpty) {
        for (int i = 0; i < taxonomie_id.length; i++) {
          request.fields['taxonomie_id[$i]'] = taxonomie_id[i].toString();
        }
      }

      // Add document file if provided (required for counselor by API)
      if (documentPath != null && documentPath.isNotEmpty) {
        final fileName = documentPath.split(RegExp(r'[/\\]')).last;
        final lower = fileName.toLowerCase();
        final contentType = lower.endsWith('.pdf')
            ? MediaType('application', 'pdf')
            : lower.endsWith('.png')
                ? MediaType('image', 'png')
                : MediaType('image', 'jpeg');
        request.files.add(
          await http.MultipartFile.fromPath(
            'document',
            documentPath,
            filename: fileName,
            contentType: contentType,
          ),
        );
      }

      print("Registration request fields: ${request.fields}");
      print("Registration request files: ${request.files.length}");

      http.StreamedResponse response = await request.send();

      // Use userDataHandling to process the response, save token, and navigate
      // This is the same flow as login
      await userDataHandling(
        response,
        context,
        isLogin: false,
        isRegister: true,
        openDocumentsAfterRegister: openDocumentsAfterRegister,
      );

      // If we reach here, registration was successful
      return {'success': true, 'message': 'Registration successful'};
    } catch (e) {
      print("Registration error: $e");
      return {
        'success': false,
        'message': 'Registration failed: ${e.toString()}',
      };
    }
  }

  // Login user method
  Future loginUser({
    required BuildContext context,
    required String role, // 'user' or 'counselor'
    required String email,
    required String password,
  }) async {
    // try {
    var request = http.Request(
      'POST',
      Uri.parse(ApiEndPoints.BASE_URL + "login"),
    );

    // Add request body
    request.body = json.encode({
      "role": role,
      "email": email,
      "fcm_token": fcmToken ?? "default-token",
      "password": password,
    });

    // Add headers
    request.headers.addAll({'Content-Type': 'application/json'});

    print("Login request body: ${request.body}");

    http.StreamedResponse response = await request.send();
    await userDataHandling(response, context, isLogin: true);

    // if (response.statusCode == 200) {
    //   // Parse response
    //   Map<String, dynamic> responseData = jsonDecode(responseBody);
    //   userModel = userModelFromJson(responseBody);
    //   notifyListeners();
    //   if (userModel!.data.role == enumUserTypes.counselor.name) {
    //     Get.to(DashboardScreen());
    //   }

    //   // return {
    //   //   'success': true,
    //   //   'message': responseData['message'] ?? 'Login successful',
    //   //   'data': responseData['data'],
    //   //   'token': responseData['token'],
    //   //   'user': responseData['user'],
    //   // };
    // } else {
    //   // Login failed
    //   Map<String, dynamic>? errorData = {};
    //   try {
    //     errorData = jsonDecode(responseBody);
    //     UIHelper.showBottomFlash(
    //       navigator!.context,
    //       title: "",
    //       message: errorData!['message'] ?? "Login failed".tr,
    //       isError: true,
    //     );
    //   } catch (e) {
    //     print("Error parsing response: $e");
    //     UIHelper.showBottomFlash(
    //       navigator!.context,
    //       title: "",
    //       message: e.toString(),
    //       isError: true,
    //     );
    //   }

    //   return {
    //     'success': false,
    //     'message': errorData?['message'] ?? 'Login failed',
    //     'errors': errorData?['errors'],
    //   };
    // }
    // } catch (e) {
    //   print("Login error: $e");
    //   return {'success': false, 'message': 'Login failed: ${e.toString()}'};
    // }
  }

  // Social login method with new API
  Future<Map<String, dynamic>> socialLoginWithAPI({
    required String name,
    required String role, // 'user' or 'counselor'
    required String email,
    required String providerId,
    required String socialType, // 'google', 'apple', 'facebook', etc.
  }) async {
    try {
      final context = navigatorKey.currentContext;
      if (context == null) {
        return {
          'success': false,
          'message': 'Unable to complete login. Please try again.',
        };
      }

      var request = http.Request(
        'POST',
        Uri.parse(ApiEndPoints.BASE_URL + "social-login"),
      );

      request.body = json.encode({
        "name": name,
        "role": role,
        if (email.isNotEmpty) "email": email,
        "fcm_token": fcmToken ?? "default-token",
        "provider_id": providerId,
        "social_type": socialType,
      });

      request.headers.addAll({'Content-Type': 'application/json'});

      print("Social login request body: ${request.body}");

      http.StreamedResponse response = await request.send();
      final success = await userDataHandling(response, context, isLogin: true);

      if (success) {
        return {
          'success': true,
          'message': 'logged in successfully.',
        };
      }

      return {
        'success': false,
        'message': 'Social login failed',
      };
    } catch (e) {
      print("Social login error: $e");
      return {
        'success': false,
        'message': 'Social login failed: ${e.toString()}',
      };
    }
  }

  Future<bool> createServiceAPI(
    BuildContext context,
    Map<String, dynamic> serviceData,
  ) async {
    try {
      // Show loading
      setLoading(true);

      // Make API call
      final response = await apiClient.request(
        url: ApiEndPoints.BASE_URL + 'service',
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer ${userModel!.data.token}',
        },
        body: serviceData,
      );

      // Hide loading
      setLoading(false);

      if (response['success'] == true) {
        String message = await translationService.translate(
          response['message'],
        );
        print("+++++message: $message");
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: CustomText(text: 'Service Updated Successfully'),
            backgroundColor: Colors.green,
          ),
        );

        // Refresh home counselor lists so category labels update immediately.
        if (context.mounted) {
          context.read<ServiceProvider>().pullRefresh();
        }

        return true;
      } else {
        // Show error message
        setLoading(false);
        String message = await translationService.translate(
          response['message'],
        );

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: CustomText(text: message),
            backgroundColor: Colors.red,
          ),
        );
        return false;
      }
    } catch (e) {
      // Hide loading
      setLoading(false);

      // Show error message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: CustomText(text: 'Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
      return false;
    }
  }

  Future setLoading(bool show) async {
    final context = Get.context;
    if (context == null || !context.mounted) {
      return;
    }

    void apply() {
      if (!context.mounted) {
        return;
      }
      final loading = context.read<LoadingProvider>();
      if (show) {
        loading.showLoading();
      } else {
        loading.hideLoading();
      }
    }

    // Avoid notifyListeners during build (e.g. API calls started from initState).
    if (WidgetsBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      apply();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => apply());
    }
  }

  // Document upload API method
  Future<Map<String, dynamic>?> uploadDocuments(
    BuildContext context,
    List<Map<String, dynamic>> documents,
  ) async {
    try {
      // Show loading
      setLoading(true);

      // Prepare multipart request
      var request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiEndPoints.BASE_URL + 'document-upload'),
      );

      // Add authorization header
      request.headers.addAll({
        'Authorization': 'Bearer ${userModel!.data.token}',
      });

      // Add documents to the request
      for (int i = 0; i < documents.length; i++) {
        final doc = documents[i];
        final filePath = doc['filePath'] as String;
        final fileName = doc['name'] as String;

        // Add document name field
        request.fields['documents[$i][name]'] = fileName;

        // Add file
        request.files.add(
          await http.MultipartFile.fromPath('documents[$i][file]', filePath),
        );
      }

      // Send request
      http.StreamedResponse response = await request.send();
      var responseBody = await response.stream.bytesToString();

      // Hide loading
      setLoading(false);

      if (response.statusCode == 200 || response.statusCode == 201) {
        var data = jsonDecode(responseBody);

        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: CustomText(text: 'Documents uploaded successfully!'),
            backgroundColor: Colors.green,
          ),
        );

        return data;
      } else {
        var data = jsonDecode(responseBody);
        String errorMessage = data['message'] ?? 'Failed to upload documents';

        // Show error message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: CustomText(text: errorMessage),
            backgroundColor: Colors.red,
          ),
        );

        return null;
      }
    } catch (e) {
      // Hide loading
      setLoading(false);

      // Show error message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: CustomText(
            text: 'Error uploading documents: ${e.toString()}',
          ),
          backgroundColor: Colors.red,
        ),
      );

      return null;
    }
  }

  // Get uploaded documents API method
  Future<List<Map<String, dynamic>>> getUploadedDocuments() async {
    try {
      Map<String, dynamic> response = await apiClient.request(
        url: ApiEndPoints.BASE_URL + "documents",
        method: 'GET',
        headers: {'Authorization': 'Bearer ${userModel!.data.token}'},
      );

      if (response['success'] == true) {
        return List<Map<String, dynamic>>.from(response['data'] ?? []);
      } else {
        print('Error fetching documents: ${response['message']}');
        return [];
      }
    } catch (e) {
      print('Error fetching documents: $e');
      return [];
    }
  }

  // Delete document API method
  Future<bool> deleteDocument(String documentId) async {
    try {
      // Use direct HTTP request to avoid API client URL concatenation issue
      var headers = {
        'Authorization': 'Bearer ${userModel!.data.token}',
        'Content-Type': 'application/json',
      };

      var request = http.Request(
        'DELETE',
        Uri.parse(ApiEndPoints.BASE_URL + 'document-delete/$documentId'),
      );

      request.headers.addAll(headers);

      http.StreamedResponse response = await request.send();
      var responseBody = await response.stream.bytesToString();

      print('Delete response status: ${response.statusCode}');
      print('Delete response body: $responseBody');

      if (response.statusCode == 200 || response.statusCode == 201) {
        try {
          var data = jsonDecode(responseBody);
          if (data['success'] == true) {
            return true;
          } else {
            print('Error deleting document: ${data['message']}');
            return false;
          }
        } catch (e) {
          // If response is not JSON, but status is 200, consider it successful
          print(
            'Response is not JSON but status is ${response.statusCode}, considering successful',
          );
          return true;
        }
      } else {
        print('Delete failed with status: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      print('Error deleting document: $e');
      return false;
    }
  }

  // Fetch user data for personal profile
  Future<UserModel?> fetchUserData() async {
    try {
      String token = userModel!.data.token;
      // Check if userModel exists and has a token
      // if (userModel == null || userModel!.data.token.isEmpty) {
      //   print('No user token available for fetchUserData');
      //   return null;
      // }

      var headers = {'Authorization': 'Bearer ${userModel!.data.token}'};
      var request = http.Request(
        'GET',
        Uri.parse(ApiEndPoints.BASE_URL + 'user'),
      );

      request.headers.addAll(headers);

      http.StreamedResponse response = await request.send();

      if (response.statusCode == 200) {
        var data = await response.stream.bytesToString();
        var jsonData = jsonDecode(data);
        print("User data fetched: " + data.toString());

        userModel = UserModel.fromJson(jsonData);
        userModel!.data.token = token;
        notifyListeners();

        return userModel;
      } else {
        print('Failed to fetch user data: ${response.statusCode}');
        print('Response: ${response.reasonPhrase}');
        return null;
      }
    } catch (e) {
      print('Error fetching user data: $e');
      return null;
    }
  }

  // Update personal information
  Future<Map<String, dynamic>> updatePersonalInfo({
    required String gender,
    required String nickName,
    required String phone,
    required String address1,
    required String address2,
    required String introduction,
    required String zip,
    File? image,
  }) async {
    try {
      // Check if userModel exists and has a token
      // if (userModel == null || userModel!.data.token.isEmpty) {
      //   print('No user token available for updatePersonalInfo');
      //   return {
      //     'success': false,
      //     'message': 'No authentication token available. Please login again.',
      //   };
      // }

      //  var headers = {'Authorization': 'Bearer ${userModel!.data.token}'};
      var headers = {'Authorization': 'Bearer ${userModel!.data.token}'};
      var request = http.MultipartRequest(
        'POST',
        Uri.parse(ApiEndPoints.BASE_URL + 'personal-info'),
      );

      request.headers.addAll(headers);

      // Add form fields
      request.fields['gender'] = gender;
      request.fields['nick_name'] = nickName;
      request.fields['phone'] = phone;
      request.fields['address1'] = address1;
      request.fields['address2'] = address2;
      request.fields['introduction'] = introduction;
      request.fields['zip'] = zip;

      // Add image if provided
      if (image != null) {
        request.files.add(
          await http.MultipartFile.fromPath('image', image.path),
        );
      }

      http.StreamedResponse response = await request.send();

      if (response.statusCode == 200) {
        var data = await response.stream.bytesToString();
        var jsonData = jsonDecode(data);
        print("Personal info updated: " + data.toString());

        return {
          'success': true,
          'data': jsonData,
          'message': 'Profile updated successfully',
        };
      } else {
        var errorData = await response.stream.bytesToString();
        print('Failed to update personal info: ${response.statusCode}');
        print('Error response: $errorData');
        String message = 'Failed to update profile';
        try {
          final decoded = jsonDecode(errorData);
          if (decoded is Map<String, dynamic>) {
            final apiMessage = decoded['message'];
            if (apiMessage is String && apiMessage.trim().isNotEmpty) {
              message = apiMessage;
            } else if (apiMessage is Map) {
              final first = apiMessage.values.firstWhere(
                (value) => value != null,
                orElse: () => null,
              );
              if (first is List && first.isNotEmpty) {
                message = first.first.toString();
              } else if (first != null) {
                message = first.toString();
              }
            }
          }
        } catch (_) {}

        return {
          'success': false,
          'message': message,
          'error': errorData,
        };
      }
    } catch (e) {
      print('Error updating personal info: $e');
      return {'success': false, 'message': 'Error updating profile: $e'};
    }
  }

  // Change password method
  Future<Map<String, dynamic>> changePassword({
    required String currentPassword,
    required String newPassword,
    required String newPasswordConfirmation,
  }) async {
    try {
      // Get token from current userModel or from SharedPreferences
      String? token;

      if (userModel != null && userModel!.data.token.isNotEmpty) {
        token = userModel!.data.token;
        print(
          'Using token from userModel for change password: ${token.substring(0, 10)}...',
        );
      } else {
        // Try to get token from SharedPreferences
        SharedPreferences prefs = await SharedPreferences.getInstance();
        token = prefs.getString('user_token');
        print(
          'Using token from SharedPreferences for change password: ${token?.substring(0, 10)}...',
        );
      }

      if (token == null || token.isEmpty) {
        print('No token available for changePassword');
        return {
          'success': false,
          'message': 'No authentication token available. Please login again.',
        };
      }

      var headers = {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

      var request = http.Request(
        'POST',
        Uri.parse(ApiEndPoints.BASE_URL + 'change-password'),
      );

      request.headers.addAll(headers);
      request.body = jsonEncode({
        'current_password': currentPassword,
        'new_password': newPassword,
        'new_password_confirmation': newPasswordConfirmation,
      });

      http.StreamedResponse response = await request.send();

      if (response.statusCode == 200) {
        var data = await response.stream.bytesToString();
        var jsonData = jsonDecode(data);
        print("Password changed successfully: " + data.toString());

        return {
          'success': true,
          'data': jsonData,
          'message': 'Password changed successfully',
        };
      } else {
        var errorData = await response.stream.bytesToString();
        print('Failed to change password: ${response.statusCode}');
        print('Error response: $errorData');

        return {
          'success': false,
          'message': 'Failed to change password',
          'error': errorData,
        };
      }
    } catch (e) {
      print('Error changing password: $e');
      return {'success': false, 'message': 'Error changing password: $e'};
    }
  }

  // Update coins directly in the user model (for immediate UI update)
  void updateCoins(int newCoins) {
    if (userModel != null) {
      userModel!.data.coins = newCoins;
      notifyListeners();
      print('Coins updated to: $newCoins');
    }
  }

  // Add coins to current balance (for immediate UI update)
  void addCoins(int coinsToAdd) {
    if (userModel != null) {
      userModel!.data.coins = (userModel!.data.coins ?? 0) + coinsToAdd;
      notifyListeners();
      print('Added $coinsToAdd coins. New balance: ${userModel!.data.coins}');
    }
  }

  // Get token for API calls
  Future<String?> getToken() async {
    if (userModel != null && userModel!.data.token.isNotEmpty) {
      return userModel!.data.token;
    }

    // Fallback to SharedPreferences if userModel is null
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token');
  }

  void callCommonApis(BuildContext context) {
    context.read<SettingProvider>().fetchEmergencyAnnouncements(context);
    //   fetchHashTags();
  }

  /// Opens [MyCouponsScreen] after a successful wallet save.
  Future<void> openMyCouponsScreen() async {
    await Get.to(() => const MyCouponsScreen());
  }

  // Register coupon
  Future<Map<String, dynamic>> registerCoupon(
    String couponCode, {
    int? couponBannerId,
    int? advertiseBannerId,
    bool openMyCouponsOnSuccess = true,
  }) async {
    try {
      String? token = await getToken();
      if (token == null || token.isEmpty) {
        return {
          'success': false,
          'message': 'No token available for coupon registration',
        };
      }

      final uri = Uri.parse(ApiEndPoints.REGISTER_COUPON);
      final response = await http.post(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'coupon_code': couponCode,
          if (couponBannerId != null && couponBannerId > 0)
            'coupon_banner_id': couponBannerId,
          if (advertiseBannerId != null && advertiseBannerId > 0)
            'advertise_banner_id': advertiseBannerId,
        }),
      );

      final jsonData = _parseApiJsonObject(response.body);
      if (jsonData == null) {
        print(
          'Coupon registration: non-JSON body HTTP ${response.statusCode} '
          'length=${response.body.length} url=$uri',
        );
        return {
          'success': false,
          'message':
              'Server returned a non-JSON response (HTTP ${response.statusCode}). '
              'Use the same API host you logged in with (on a real device, replace 10.0.2.2 with your PC LAN IP).',
        };
      }

      if (kDebugMode) {
        debugPrint(
          'Coupon registration HTTP ${response.statusCode}: ${response.body}',
        );
      }

      final apiSuccess =
          jsonData['success'] == true || jsonData['success'] == 1;
      final message = messageFromCouponRegisterApiJson(jsonData);
      final alreadyRegistered =
          response.statusCode == 409 &&
          isCouponAlreadyRegisteredMessage(message);

      if (apiSuccess) {
        await fetchBannersAndCoupons();
        await fetchRegisteredCoupons();
        if (openMyCouponsOnSuccess) {
          await openMyCouponsScreen();
        }
        return {
          'success': true,
          'message':
              message.isNotEmpty
                  ? message
                  : 'Coupon registered successfully',
        };
      }

      if (alreadyRegistered) {
        await fetchRegisteredCoupons();
        final inAvailableWallet = couponBannerId != null &&
            couponBannerId > 0 &&
            userHasAvailableRegistrationForCouponBanner(couponBannerId);
        if (inAvailableWallet) {
          if (openMyCouponsOnSuccess) {
            await openMyCouponsScreen();
          }
          return {
            'success': false,
            'alreadyRegistered': true,
            'message': message.isNotEmpty
                ? message
                : 'You have already registered this coupon.',
          };
        }
      }

      return {
        'success': false,
        'message': message.isNotEmpty
            ? message
            : 'Failed to register coupon',
        'data': jsonData['data'],
        'statusCode': response.statusCode,
      };
    } catch (e) {
      print('Exception in registerCoupon: $e');
      return {'success': false, 'message': 'Error registering coupon: $e'};
    }
  }

  // Fetch registered coupons
  bool _isCouponUnavailable(RegisteredCoupon registration) =>
      registration.used || registration.isExpired;

  void _applyRegisteredCouponPartition(List<RegisteredCoupon> all) {
    final seen = <int>{};
    final unique = <RegisteredCoupon>[];
    for (final registration in all) {
      if (seen.add(registration.id)) {
        unique.add(registration);
      }
    }

    _allRegisteredCoupons = unique;
    _splitRegisteredCoupons(unique);
  }

  void _splitRegisteredCoupons(List<RegisteredCoupon> unique) {
    registeredCoupons =
        unique.where((r) => !_isCouponUnavailable(r)).toList();
    usedAndExpiredCoupons =
        unique.where(_isCouponUnavailable).toList();
  }

  /// Re-evaluates expiry against the current time without an API round-trip.
  void refreshRegisteredCouponPartition() {
    if (_allRegisteredCoupons.isEmpty) {
      return;
    }
    _splitRegisteredCoupons(_allRegisteredCoupons);
    notifyListeners();
  }

  void _clearRegisteredCouponLists() {
    _allRegisteredCoupons = [];
    registeredCoupons = [];
    usedAndExpiredCoupons = [];
  }

  Future fetchRegisteredCoupons() async {
    try {
      String? token = await getToken();
      if (token == null || token.isEmpty) {
        print('No token available for registered coupons API');
        return;
      }

      final uri = Uri.parse(ApiEndPoints.REGISTERED_COUPONS);
      final response = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      final jsonData = _parseApiJsonObject(response.body);
      if (jsonData == null) {
        print(
          'Registered coupons: non-JSON HTTP ${response.statusCode} url=$uri',
        );
        _clearRegisteredCouponLists();
        notifyListeners();
        return;
      }

      print('Registered coupons API Response: ${response.body}');

      if (response.statusCode == 200 &&
          (jsonData['success'] == true || jsonData['success'] == 1) &&
          jsonData['data'] != null) {
        var registeredCouponData = RegisteredCouponData.fromJson(
          jsonData['data'] as Map<String, dynamic>,
        );
        _applyRegisteredCouponPartition([
          ...registeredCouponData.registeredCoupons,
          ...registeredCouponData.usedAndExpiredCoupons,
        ]);
        notifyListeners();
      } else {
        print(
          'Registered coupons API Error: ${response.statusCode} ${response.reasonPhrase}',
        );
        _clearRegisteredCouponLists();
        notifyListeners();
      }
    } catch (e) {
      print('Exception in fetchRegisteredCoupons: $e');
      _clearRegisteredCouponLists();
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>> deleteRegisteredCoupon(int id) async {
    try {
      String? token = await getToken();
      if (token == null || token.isEmpty) {
        return {
          'success': false,
          'message': 'No token available for delete coupon API',
        };
      }

      final response = await http.delete(
        Uri.parse(ApiEndPoints.registeredCouponDelete(id)),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      );

      final jsonData = _parseApiJsonObject(response.body);
      if (jsonData == null) {
        return {
          'success': false,
          'message':
              'Server returned a non-JSON response (HTTP ${response.statusCode}).',
        };
      }

      final apiSuccess =
          jsonData['success'] == true || jsonData['success'] == 1;
      final message = jsonData['message']?.toString() ?? '';

      if (apiSuccess) {
        usedAndExpiredCoupons.removeWhere((c) => c.id == id);
        notifyListeners();
        await fetchRegisteredCoupons();
        return {
          'success': true,
          'message': message.isNotEmpty
              ? message
              : 'Coupon removed successfully',
        };
      }

      return {
        'success': false,
        'message': message.isNotEmpty
            ? message
            : 'Failed to delete coupon',
        'statusCode': response.statusCode,
      };
    } catch (e) {
      print('Exception in deleteRegisteredCoupon: $e');
      return {
        'success': false,
        'message': 'Error deleting coupon: $e',
      };
    }
  }
}
