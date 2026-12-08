import 'dart:async';
import 'dart:convert';

import 'package:deepinheart/Controller/Model/texnomy_model.dart';
import 'package:deepinheart/config/api_endpoints.dart';
import 'package:http/http.dart' as http;
import 'package:deepinheart/screens/auth/document_registeration_screen.dart';
import 'package:deepinheart/screens/auth/login_View.dart';
import 'package:deepinheart/screens/auth/widget/category_gridview.dart';
import 'package:deepinheart/screens/auth/widget/custom_socialbuttons.dart';
import 'package:deepinheart/screens/auth/widget/custom_tabbar.dart';
import 'package:deepinheart/screens/auth/widget/identity_verification_card.dart';
import 'package:deepinheart/Controller/Viewmodel/identity_verification_provider.dart';
import 'package:deepinheart/screens/mypage/views/language_settings_dialog.dart';
import 'package:deepinheart/views/custom_appbar.dart';
import 'package:deepinheart/views/logo_view.dart';
import 'package:flutter/foundation.dart'
    show debugPrint, defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:deepinheart/Controller/Viewmodel/loading_provider.dart';
import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/Controller/Viewmodel/setting_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:deepinheart/views/colors.dart';
import 'package:deepinheart/views/custom_button.dart';
import 'package:deepinheart/views/custom_text.dart';
import 'package:deepinheart/views/custom_textfieldphone.dart';
import 'package:deepinheart/views/custom_textfiled.dart';
import 'package:deepinheart/views/font_constants.dart';
import 'package:deepinheart/views/ui_helpers.dart';

class RegisterScreen extends StatefulWidget {
  RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  TextEditingController password = TextEditingController();
  TextEditingController cpassword = TextEditingController();
  TextEditingController nameController = TextEditingController();

  TextEditingController email = TextEditingController();
  Color emailBorderColor = Colors.transparent;
  Color passwordBorderColor = Colors.transparent;
  Color suffixIconColor = Colors.transparent;

  bool isPasswordVisible = false;
  bool iscPasswordVisible = false;

  // Email existence check variables
  bool _isCheckingEmail = false;
  bool? _emailExists;
  Timer? _emailCheckTimer;

  bool _isChecked = false;
  bool isRegularUser = true;
  GlobalKey<FormState> formKey = GlobalKey<FormState>();

  String usermaneError = "";
  String passwordError = "";
  String emailError = "";
  String phoneError = "";

  /// Dial code digits only (e.g. `82`, `92`). Never include `+`.
  String selectedCountry = '82';
  String selectedIso2 = 'KR';
  TextEditingController phone = TextEditingController();

  // OTP verification variables
  String? verificationId;
  bool isOtpSent = false;
  bool isOtpVerified = false;
  bool _otpRequestInFlight = false;
  int? resendToken;
  Timer? _otpSafetyTimer;
  TextEditingController otpController = TextEditingController();

  List<FocusNode> otpFocusNodes = List.generate(6, (index) => FocusNode());

  // Timer variables
  Timer? _timer;
  int _countdown = 300; // 5 minutes in seconds
  final Map<String, List<String>> sections = {
    'fortune_telling': [
      'tarot',
      'saju',
      'sinjeom',
      'jakmyeong',
      'pungsujiri',
      'gwansang_songeum',
    ],
    'psych_counseling': [
      'simni_sangdam',
      'simni_geomsa',
      'yeonae_sangdam',
      'gomin_sangdam',
    ],
  };

  final List<Category> selectedFortunes = [];
  final List<Category> selectedCounslings = [];

  @override
  void initState() {
    super.initState();
    email.addListener(_onEmailChanged);
    // Drop any stale verification from a previous visit to this screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<IdentityVerificationProvider>().reset();
    });
  }

  // Handle email text changes with debouncing
  void _onEmailChanged() {
    _emailCheckTimer?.cancel();
    _emailExists = null; // Reset email exists status

    final emailValue = email.text.trim();
    if (emailValue.isEmpty) {
      setState(() {
        _isCheckingEmail = false;
        _emailExists = null;
      });
      return;
    }

    // Only check if email is valid format
    if (!UIHelper.isEmailValid(emailValue)) {
      setState(() {
        _isCheckingEmail = false;
        _emailExists = null;
      });
      return;
    }

    // Debounce: wait 500ms after user stops typing
    _emailCheckTimer = Timer(Duration(milliseconds: 500), () {
      _checkEmailExists(emailValue);
    });
  }

  // Check if email already exists via API
  Future<void> _checkEmailExists(String emailValue) async {
    if (!mounted) return;

    setState(() {
      _isCheckingEmail = true;
      _emailExists = null;
    });

    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiEndPoints.BASE_URL}check-exit-email'),
      );

      request.fields['email'] = emailValue;

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _isCheckingEmail = false;
          _emailExists = data['data'] == true; // true means email exists
        });
      } else {
        setState(() {
          _isCheckingEmail = false;
          _emailExists = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isCheckingEmail = false;
        _emailExists = null;
      });
      print('Error checking email: $e');
    }
  }

  @override
  void dispose() {
    _cancelOtpSafetyTimer();
    _timer?.cancel();
    _emailCheckTimer?.cancel();
    email.removeListener(_onEmailChanged);

    for (var focusNode in otpFocusNodes) {
      focusNode.dispose();
    }
    super.dispose();
  }

  // Start countdown timer
  void _startTimer() {
    _countdown = 300; // Reset to 5 minutes
    _timer?.cancel();
    _timer = Timer.periodic(Duration(seconds: 1), (timer) {
      if (_countdown > 0) {
        setState(() {
          _countdown--;
        });
      } else {
        _timer?.cancel();
      }
    });
  }

  // Format timer display
  String _formatTime(int seconds) {
    int minutes = seconds ~/ 60;
    int remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(1, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  // Build email suffix icon based on state
  Widget _buildEmailSuffixIcon() {
    if (_isCheckingEmail) {
      // Show circular progress indicator while checking
      return SizedBox(
        width: 20,
        height: 20,
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
          ),
        ),
      );
    } else if (_emailExists == true) {
      // Show error icon if email exists
      return Icon(Icons.error_outline, size: 20, color: Colors.red);
    } else if (_emailExists == false) {
      // Show success icon if email is available
      return Icon(Icons.check_circle_outline, size: 20, color: Colors.green);
    } else {
      // Default email icon
      return Icon(Icons.email, size: 20, color: suffixIconColor);
    }
  }

  // Get OTP from individual controllers
  String _getOTP() {
    return otpController.text;
  }

  bool get _isKoreaSelected {
    final digits = selectedCountry.replaceAll(RegExp(r'\D'), '');
    return digits == '82';
  }

  /// Bootpay identity replaces Firebase phone OTP (admin ON + Korea only).
  bool _useIdentity(SettingProvider settings) =>
      settings.ageVerificationEnabled && _isKoreaSelected;

  Future<void> _verifyIdentity() async {
    UIHelper.hideKeyboard(context);
    final settings = context.read<SettingProvider>();
    final provider = context.read<IdentityVerificationProvider>();

    final result = await provider.verify(
      context: context,
      androidAppId: settings.bootpayAndroidAppId,
      iosAppId: settings.bootpayIosAppId,
      jsAppId: settings.bootpayJsAppId,
    );
    if (!mounted) return;

    if (result == null) {
      if (provider.failure != IdentityVerifyFailure.cancelled) {
        UIHelper.showBottomFlash(
          context,
          title: "",
          message: IdentityVerificationCard.failureMessage(provider),
          isError: true,
        );
      }
      return;
    }

    setState(() {
      nameController.text = result.name;
      selectedCountry = '82';
      selectedIso2 = 'KR';
      phone.text = result.phone;
    });
  }

  /// Builds E.164 from dial code + national number.
  /// Strips a leading trunk `0` (KR `010…` → `+8210…`, PK `03…` → `+923…`).
  String _e164PhoneNumber() {
    final countryDigits = selectedCountry.replaceAll(RegExp(r'\D'), '');
    var national = phone.text.replaceAll(RegExp(r'\D'), '');
    if (national.startsWith('0')) {
      national = national.substring(1);
    }
    return '+$countryDigits$national';
  }

  /// Client-side E.164 checks before calling Firebase (clearer than raw Firebase text).
  String? _validateE164ForOtp(String e164) {
    final national = phone.text.replaceAll(RegExp(r'\D'), '');
    final nationalNoTrunk =
        national.startsWith('0') ? national.substring(1) : national;
    final country = selectedCountry.replaceAll(RegExp(r'\D'), '');

    if (nationalNoTrunk.isEmpty) {
      return 'Please enter phone number'.tr;
    }

    // Reject obvious country/number mismatches (e.g. PK mobile under +82).
    if (country == '82') {
      // KR mobile: 10XXXXXXXX (10 digits starting with 10)
      if (!RegExp(r'^10\d{8}$').hasMatch(nationalNoTrunk)) {
        return 'phone_otp_invalid_number'.tr;
      }
    } else if (country == '92') {
      // PK mobile: 3XXXXXXXXX (10 digits starting with 3)
      if (!RegExp(r'^3\d{9}$').hasMatch(nationalNoTrunk)) {
        return 'phone_otp_invalid_number'.tr;
      }
    } else if (nationalNoTrunk.length < 8 || nationalNoTrunk.length > 12) {
      return 'phone_otp_invalid_number'.tr;
    }

    if (!RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(e164)) {
      return 'phone_otp_invalid_number'.tr;
    }
    return null;
  }

  void _cancelOtpSafetyTimer() {
    _otpSafetyTimer?.cancel();
    _otpSafetyTimer = null;
  }

  void _finishOtpRequest({required LoadingProvider loading}) {
    _cancelOtpSafetyTimer();
    _otpRequestInFlight = false;
    loading.hideLoading();
  }

  /// Maps Firebase Phone Auth failures to a short, code-specific UI string.
  String _phoneOtpErrorMessage(Object error) {
    final raw = error is FirebaseAuthException
        ? '${error.code} ${error.message ?? ''}'
        : error.toString();
    debugPrint('Firebase phone OTP error: $raw');

    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'invalid-phone-number':
          return 'phone_otp_invalid_number'.tr;
        case 'too-many-requests':
          return 'phone_otp_too_many_requests'.tr;
        case 'quota-exceeded':
          return 'phone_otp_quota_exceeded'.tr;
        case 'session-expired':
        case 'code-expired':
          return 'phone_otp_code_expired'.tr;
        case 'invalid-verification-code':
        case 'invalid-verification-id':
          return 'phone_otp_invalid_code'.tr;
        case 'credential-already-in-use':
        case 'account-exists-with-different-credential':
        case 'email-already-in-use':
          return 'phone_otp_already_registered'.tr;
        case 'missing-client-identifier':
        case 'app-not-authorized':
        case 'invalid-app-credential':
        case 'unknown':
          // Android often returns unknown + Play Integrity / app identifier text.
          break;
        case 'network-request-failed':
          return 'phone_otp_network_error'.tr;
        case 'captcha-check-failed':
        case 'web-context-cancelled':
        case 'web-context-already-presented':
          return 'phone_otp_recaptcha_failed'.tr;
        case 'internal-error':
          return 'phone_otp_internal_error'.tr;
      }

      final lower = '${error.code} ${error.message ?? ''}'.toLowerCase();
      if (lower.contains('missing initial state') ||
          lower.contains('sessionstorage') ||
          lower.contains('storage-partitioned') ||
          lower.contains('browser session')) {
        return 'phone_otp_browser_state_error'.tr;
      }
      if (lower.contains('app identifier') ||
          lower.contains('play integrity') ||
          lower.contains('missing_client_identifier') ||
          lower.contains('safety net') ||
          lower.contains('at_hash') ||
          lower.contains('app credential')) {
        return 'phone_otp_app_identifier_error'.tr;
      }
      if (lower.contains('recaptcha') || lower.contains('captcha')) {
        return 'phone_otp_recaptcha_failed'.tr;
      }
      if (lower.contains('blocked') || lower.contains('unusual activity')) {
        return 'phone_otp_too_many_requests'.tr;
      }
      if (error.message?.trim().isNotEmpty == true) {
        return error.message!;
      }
      return 'Verification failed'.tr;
    }

    final lower = error.toString().toLowerCase();
    if (lower.contains('socket') ||
        lower.contains('network') ||
        lower.contains('timeout')) {
      return 'phone_otp_network_error'.tr;
    }
    return 'Error sending OTP'.tr;
  }

  void _showOtpFlash(String message, {required bool isError}) {
    if (!mounted) return;
    UIHelper.showBottomFlash(
      context,
      title: "",
      message: message,
      isError: isError,
    );
  }

  void _syncPhoneCountry({
    required String dialCode,
    required String iso2,
  }) {
    final next = dialCode.replaceAll(RegExp(r'\D'), '');
    if (next.isEmpty) return;
    setState(() {
      if (next != '82' &&
          context.read<IdentityVerificationProvider>().isVerified) {
        context.read<IdentityVerificationProvider>().reset();
      }
      selectedCountry = next;
      selectedIso2 = iso2.toUpperCase();
      isOtpSent = false;
      isOtpVerified = false;
      verificationId = null;
    });
  }

  static const MethodChannel _installSourceChannel =
      MethodChannel('com.deepinheart.deepinheart/install_source');

  /// Play Integrity only works for Play Store installs. Until the app is on
  /// Play, sideloaded APKs must use reCAPTCHA (Custom Tabs).
  Future<bool> _isInstalledFromPlayStore() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final result =
          await _installSourceChannel.invokeMethod<bool>('isInstalledFromPlayStore');
      return result == true;
    } catch (e) {
      debugPrint('install source check failed: $e');
      return false;
    }
  }

  /// True when Play Integrity / SafetyNet / app credential attestation failed.
  bool _isAppVerifyFailure(FirebaseAuthException error) {
    final code = error.code.toLowerCase();
    if (code == 'missing-client-identifier' ||
        code == 'invalid-app-credential' ||
        code == 'app-not-authorized') {
      return true;
    }
    final lower = '${error.code} ${error.message ?? ''}'.toLowerCase();
    return lower.contains('app identifier') ||
        lower.contains('play integrity') ||
        lower.contains('safety net') ||
        lower.contains('safetynet') ||
        lower.contains('missing_client_identifier') ||
        lower.contains('app credential');
  }

  // Send OTP to phone number
  Future<void> _sendOTP({bool? forceRecaptcha}) async {
    if (_otpRequestInFlight) return;

    if (phone.text.trim().isEmpty) {
      _showOtpFlash('Please enter phone number'.tr, isError: true);
      return;
    }

    final phoneNumber = _e164PhoneNumber();
    final formatError = _validateE164ForOtp(phoneNumber);
    if (formatError != null) {
      _showOtpFlash(formatError, isError: true);
      return;
    }

    // Not on Play Store yet → always start with reCAPTCHA (Integrity cannot pass).
    final useRecaptcha = forceRecaptcha ??
        !(await _isInstalledFromPlayStore());

    final loadingProvider = context.read<LoadingProvider>();
    _otpRequestInFlight = true;
    loadingProvider.showLoading();

    // If Firebase never calls codeSent/verificationFailed (reCAPTCHA hang), unlock UI.
    _cancelOtpSafetyTimer();
    _otpSafetyTimer = Timer(const Duration(seconds: 90), () {
      if (!_otpRequestInFlight || !mounted) return;
      _finishOtpRequest(loading: loadingProvider);
      _showOtpFlash('phone_otp_timeout'.tr, isError: true);
    });

    try {
      debugPrint('=== SENDING OTP DEBUG ===');
      debugPrint("Phone Number: '$phoneNumber'");
      debugPrint("Country Code: '$selectedCountry'");
      debugPrint("ISO2: '$selectedIso2'");
      debugPrint("Phone Text: '${phone.text}'");
      debugPrint('forceResendingToken: $resendToken');
      debugPrint('forceRecaptcha: $useRecaptcha');
      debugPrint('=========================');

      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await FirebaseAuth.instance.setSettings(
          forceRecaptchaFlow: useRecaptcha,
        );
      }

      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        forceResendingToken: resendToken,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {
          if (!mounted) return;
          _finishOtpRequest(loading: loadingProvider);
          final code = credential.smsCode;
          if (code != null && code.isNotEmpty) {
            otpController.text = code;
            await _verifyOTP(code);
          } else {
            await _completePhoneCredential(credential);
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          if (!mounted) return;
          debugPrint(
            'verificationFailed code=${e.code} message=${e.message}',
          );

          // Safety net: if Integrity path still fails, one reCAPTCHA retry.
          if (!useRecaptcha &&
              !kIsWeb &&
              defaultTargetPlatform == TargetPlatform.android &&
              _isAppVerifyFailure(e)) {
            _finishOtpRequest(loading: loadingProvider);
            debugPrint(
              'App verify failed; retrying OTP with forceRecaptchaFlow',
            );
            Future.microtask(() => _sendOTP(forceRecaptcha: true));
            return;
          }

          _finishOtpRequest(loading: loadingProvider);
          _showOtpFlash(_phoneOtpErrorMessage(e), isError: true);
        },
        codeSent: (String verificationId, int? forceResendingToken) {
          if (!mounted) return;
          _finishOtpRequest(loading: loadingProvider);

          debugPrint('=== OTP SENT DEBUG ===');
          debugPrint("Verification ID: '$verificationId'");
          debugPrint('Resend Token: $forceResendingToken');
          debugPrint('======================');

          setState(() {
            this.verificationId = verificationId;
            resendToken = forceResendingToken;
            isOtpSent = true;
            isOtpVerified = false;
          });
          _startTimer();
          _showOtpFlash(
            'phone_otp_sent_to'.trParams({'phone': phoneNumber}),
            isError: false,
          );
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          this.verificationId = verificationId;
        },
      );
    } catch (e) {
      if (!mounted) return;
      _finishOtpRequest(loading: loadingProvider);
      _showOtpFlash(_phoneOtpErrorMessage(e), isError: true);
    }
  }

  Future<void> _completePhoneCredential(PhoneAuthCredential credential) async {
    final loadingProvider = context.read<LoadingProvider>();
    loadingProvider.showLoading();
    try {
      try {
        await FirebaseAuth.instance.signInWithCredential(credential);
        await FirebaseAuth.instance.signOut();
      } catch (signInError) {
        final text = signInError.toString();
        final pigeonGlitch = text.contains('PigeonUserDetails') ||
            text.contains("type 'List<Object?>'");
        if (!pigeonGlitch) rethrow;
        try {
          await FirebaseAuth.instance.signOut();
        } catch (_) {}
      }

      _timer?.cancel();
      if (!mounted) return;
      setState(() => isOtpVerified = true);
      loadingProvider.hideLoading();
      _showOtpFlash('Phone number verified successfully'.tr, isError: false);
    } catch (e) {
      loadingProvider.hideLoading();
      _showOtpFlash(_phoneOtpErrorMessage(e), isError: true);
    }
  }

  // Verify OTP
  Future<void> _verifyOTP(String otp) async {
    final code = otp.trim();
    if (verificationId == null) {
      _showOtpFlash('Please send OTP first'.tr, isError: true);
      return;
    }
    if (code.length != 6 || int.tryParse(code) == null) {
      _showOtpFlash('Please enter 6-digit OTP'.tr, isError: true);
      return;
    }

    debugPrint('=== OTP DEBUG INFO ===');
    debugPrint("Entered OTP: '$code'");
    debugPrint("Verification ID: '$verificationId'");
    debugPrint("Phone Number: '${_e164PhoneNumber()}'");
    debugPrint('=====================');

    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId!,
      smsCode: code,
    );
    await _completePhoneCredential(credential);
  }

  // Register user method
  Future<void> _registerUser() async {
    try {
      LoadingProvider loadingProvider = context.read<LoadingProvider>();
      UserViewModel userViewModel = context.read<UserViewModel>();

      loadingProvider.showLoading();

      // Prepare specialties for counselors
      List<int> specialties = [];
      if (!isRegularUser) {
        // Add fortune telling specialties
        for (var fortune in selectedFortunes) {
          specialties.add(fortune.id);
        }
        // Add counseling specialties
        for (var counseling in selectedCounslings) {
          specialties.add(counseling.id);
        }
      }

      // Format phone number (only if phone registration is enabled)
      String? phoneNumber;
      final settingProvider = context.read<SettingProvider>();
      final identity = context.read<IdentityVerificationProvider>().identity;
      final useIdentity = _useIdentity(settingProvider) && identity != null;
      if (useIdentity) {
        phoneNumber = '+${identity.phone.replaceAll(RegExp(r'\D'), '')}';
      } else if (settingProvider.isPhoneRegistrationEnabled) {
        phoneNumber = _e164PhoneNumber();
        print("Phone Number: $phoneNumber");
      }

      // Call registration API
      // userDataHandling will handle success/error messages and navigation
      await userViewModel.registerUserWithAPI(
        context: context,
        name: nameController.text.trim(),
        nickName: nameController.text.trim(), // Using name as nickName for now
        role: enumUserTypes.user.name, // Only regular users use this method
        email:
            settingProvider.isEmailRegistrationEnabled ? email.text.trim() : '',
        phone: phoneNumber ?? '',
        password: password.text,
        passwordConfirmation: cpassword.text,
        documentPath: null, // No document for regular users
        category_id: null, // No specialties for regular users
        countryCode: useIdentity ? '82' : null,
        countryIso2: useIdentity ? 'KR' : selectedIso2,
        verificationToken: useIdentity ? identity.token : null,
      );

      // userDataHandling handles loading state, so we don't need to hide it here
    } catch (e) {
      LoadingProvider loadingProvider = context.read<LoadingProvider>();
      loadingProvider.hideLoading();

      print("Registration error: $e");
      UIHelper.showBottomFlash(
        context,
        title: "",
        message: "Registration failed: ${e.toString()}",
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        UIHelper.hideKeyboard(context);
      },
      child: Scaffold(
        appBar: customAppBar(
          title: "Sign Up".tr,
          leading: Container(width: 0.0),
          action: [
            IconButton(
              icon: Icon(
                Icons.language,
                color:
                    Theme.of(context).brightness == Brightness.dark
                        ? Colors.white
                        : Colors.black,
              ),
              onPressed: () async {
                await showDialog(
                  context: context,
                  builder: (_) => LanguageDialog(),
                );
                if (mounted) {
                  setState(() {});
                }
              },
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 21),
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom + 32.h,
            ),
            child: Form(
              key: formKey,
              child: Column(
                children: [
                  //   SizedBox(height: topPadding),
                  LogoView(height: 80.0, width: 80.0),
                  UIHelper.verticalSpaceSm,
                  CustomText(
                    text: AppName,
                    fontSize: FontConstants.font_13,
                    weight: FontWeightConstants.medium,
                  ),
                  // SizedBox(height: 10),
                  UIHelper.verticalSpaceL,
                  CustomTabBar(
                    tabs: ['Regular User'.tr, 'Counselor'.tr],
                    initialIndex: isRegularUser ? 0 : 1,
                    onTabChanged: (index) {
                      setState(() {
                        isRegularUser = (index == 0);
                      });
                    },
                  ),

                  SizedBox(height: 25),
                  // Identity first: verified name/phone/birth/gender auto-fill below.
                  Consumer2<SettingProvider, IdentityVerificationProvider>(
                    builder: (context, settingProvider, idProvider, child) {
                      final identityMode = _useIdentity(settingProvider);
                      final forceIdentity =
                          settingProvider.ageVerificationEnabled &&
                          !settingProvider.isPhoneRegistrationEnabled;
                      if (!identityMode && !forceIdentity) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: IdentityVerificationCard(
                          provider: idProvider,
                          onVerify: _verifyIdentity,
                        ),
                      );
                    },
                  ),
                  Consumer<SettingProvider>(
                    builder: (context, settingProvider, child) {
                      // Get validation settings for better error messages
                      final minLength = settingProvider.minNicknameLength;
                      final maxLength = settingProvider.maxNicknameLength;
                      final allowSpecialChars =
                          settingProvider.allowSpecialCharactersInNickname;

                      final nameLocked =
                          context
                              .watch<IdentityVerificationProvider>()
                              .isVerified &&
                          _useIdentity(settingProvider);
                      return Customtextfield(
                        controller: nameController,
                        readOnly: nameLocked,
                        required: true,
                        hint: "Enter your name".tr,
                        text: "Name".tr,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        // prefix: Icon(Icons.email),
                        keyboard: TextInputType.emailAddress,
                        suffix: Icon(
                          Icons.email,
                          size: 20,
                          color: suffixIconColor,
                        ),
                        validator: (value) {
                          // First check if empty
                          if (value == null || value.trim().isEmpty) {
                            return "Please insert name".tr;
                          }
                          // Verified names come from the identity provider.
                          if (nameLocked) return null;

                          final trimmedValue = value.trim();

                          // Apply all nickname validation rules from settings
                          // Check minimum length
                          if (minLength > 0 &&
                              trimmedValue.length < minLength) {
                            return "${"Name must be at least".tr} $minLength ${"characters".tr}${"or more required".tr}";
                          }

                          // Check maximum length
                          if (maxLength > 0 &&
                              trimmedValue.length > maxLength) {
                            return "${"Name must not exceed".tr} $maxLength ${"characters maximum".tr}";
                          }

                          // Check for prohibited words
                          final prohibitedWords =
                              settingProvider.prohibitedWords;
                          if (prohibitedWords.isNotEmpty) {
                            final prohibitedList =
                                prohibitedWords
                                    .split(',')
                                    .map((w) => w.trim().toLowerCase())
                                    .where((w) => w.isNotEmpty)
                                    .toList();
                            final lowerValue = trimmedValue.toLowerCase();
                            for (String word in prohibitedList) {
                              if (lowerValue.contains(word)) {
                                return "Name contains prohibited word".tr;
                              }
                            }
                          }

                          // Check special characters restriction
                          if (!allowSpecialChars) {
                            final specialCharRegex = RegExp(
                              r'[!@#$%^&*(),.?":{}|<>\[\]\\/;+=_-]',
                            );
                            if (specialCharRegex.hasMatch(trimmedValue)) {
                              return "Name cannot contain special characters"
                                  .tr;
                            }
                          }

                          // All validations passed
                          return null;
                        },
                      );
                    },
                  ),
                  SizedBox(height: 5),

                  // Email field - only show if email registration is enabled
                  Consumer<SettingProvider>(
                    builder: (context, settingProvider, child) {
                      if (!settingProvider.isEmailRegistrationEnabled) {
                        return SizedBox.shrink();
                      }
                      return Column(
                        children: [
                          Customtextfield(
                            controller: email,
                            required: true,
                            hint: "example@gmail.com".tr,
                            text: "Email".tr,
                            autovalidateMode:
                                AutovalidateMode.onUserInteraction,
                            keyboard: TextInputType.emailAddress,
                            showPasswordToggle: false,
                            suffix: _buildEmailSuffixIcon(),
                            validator: (value) {
                              if (value!.isEmpty) {
                                return "Please insert email".tr;
                              } else if (!UIHelper.isEmailValid(value)) {
                                return "Insert valid email".tr;
                              } else if (_emailExists == true) {
                                return "Email already exists".tr;
                              } else {
                                return null;
                              }
                            },
                          ),
                          SizedBox(height: 5),
                        ],
                      );
                    },
                  ),

                  Customtextfield(
                    controller: password,
                    required: true,
                    hint: "Please enter your password".tr,
                    text: "Password".tr,
                    egText:
                        "Minimum 8 characters with letters, numbers, and special characters"
                            .tr,
                    isObscure: !isPasswordVisible,
                    showPasswordToggle: true,
                    //  prefix: Icon(Icons.lock),
                    validator: (value) {
                      if (value!.isEmpty) {
                        return "Insert password".tr;
                      } else if (value.length < 6) {
                        return "Password must grather than 6".tr;
                      } else {
                        return null;
                      }
                    },

                    suffix: GestureDetector(
                      onTap: () {
                        setState(() {
                          isPasswordVisible = !isPasswordVisible;
                        });
                      },
                      child: Icon(
                        isPasswordVisible
                            ? Icons.visibility
                            : Icons.visibility_off,
                        size: 20,
                        color: context.textPrimaryColor,
                      ),
                    ),
                  ),
                  SizedBox(height: 5),
                  SizedBox(height: 5),
                  Customtextfield(
                    controller: cpassword,
                    required: true,
                    hint: "Please re-enter your password".tr,
                    text: "Confirm password".tr,
                    isObscure: !iscPasswordVisible,
                    showPasswordToggle: true,
                    //  prefix: Icon(Icons.lock),
                    validator: (value) {
                      if (value!.isEmpty) {
                        return "Insert confirm password".tr;
                      } else if (value.length < 6) {
                        return "Confirm password must grather than 6".tr;
                      } else {
                        return null;
                      }
                    },

                    suffix: GestureDetector(
                      onTap: () {
                        setState(() {
                          iscPasswordVisible = !iscPasswordVisible;
                        });
                      },
                      child: Icon(
                        iscPasswordVisible
                            ? Icons.visibility
                            : Icons.visibility_off,
                        size: 20,
                        color: context.textPrimaryColor,
                      ),
                    ),
                  ),

                  SizedBox(height: 5),
                  // Phone / OTP (identity card is above Name).
                  Consumer2<SettingProvider, IdentityVerificationProvider>(
                    builder: (context, settingProvider, idProvider, child) {
                      if (!settingProvider.isPhoneRegistrationEnabled) {
                        return const SizedBox.shrink();
                      }
                      // After Korea identity success, phone comes from Bootpay.
                      if (_useIdentity(settingProvider) &&
                          idProvider.isVerified) {
                        return const SizedBox.shrink();
                      }
                      final identityMode = _useIdentity(settingProvider);
                      return Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: CustomTextFieldPhone(
                                  required: !identityMode,
                                  text: "Phone Number".tr,
                                  hint: "Enter your phone number".tr,
                                  validator: (value) {
                                    if (identityMode) return null;
                                    if (value!.number.isEmpty) {
                                      return "Insert phone".tr;
                                    }
                                    return null;
                                  },
                                  controller: phone,
                                  onCountryChanged: (country) {
                                    _syncPhoneCountry(
                                      dialCode: country.dialCode,
                                      iso2: country.code,
                                    );
                                  },
                                  onChanged: (data) {
                                    _syncPhoneCountry(
                                      dialCode: data.countryCode,
                                      iso2: data.countryISOCode,
                                    );
                                    setState(() {
                                      phone.text = data.number;
                                    });
                                  },
                                ),
                              ),
                              if (!identityMode) ...[
                                UIHelper.horizontalSpaceSm,
                                Container(
                                  width: 115.w,
                                  height: 50,
                                  margin: EdgeInsets.only(top: 15),
                                  child: CustomButton(
                                    () async {
                                      await _sendOTP();
                                    },
                                    text:
                                        isOtpSent
                                            ? "Resend".tr
                                            : "Send Code".tr,
                                    fsize: FontConstants.font_12,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          SizedBox(height: 5),
                        ],
                      );
                    },
                  ),

                  // OTP Field
                  if (isOtpSent &&
                      !_useIdentity(context.watch<SettingProvider>())) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,

                      children: [
                        Expanded(
                          child: Customtextfield(
                            required: true,
                            controller: otpController,
                            keyboard: TextInputType.number,
                            text: "Verification Code".tr,
                            hint: "Enter Verification Code".tr,
                            formate: FilteringTextInputFormatter.digitsOnly,
                            onChanged: (data) {},
                          ),
                        ),
                        UIHelper.horizontalSpaceSm,
                        Container(
                          width: 115.w,
                          height: 50,
                          margin: EdgeInsets.only(top: 15),
                          child: CustomButton(
                            () async {
                              String otp = _getOTP();
                              if (otp.length == 6) {
                                await _verifyOTP(otp);
                              } else {
                                UIHelper.showBottomFlash(
                                  context,
                                  title: "",
                                  message: "Please enter 6-digit OTP".tr,
                                  isError: true,
                                );
                              }
                            },
                            text: "Verify".tr,
                            fsize: FontConstants.font_12,
                          ),
                        ),
                      ],
                    ),

                    // Individual OTP Input Boxes
                    SizedBox(height: 5),

                    // Timer
                    Align(
                      alignment: Alignment.centerLeft,
                      child:
                          isOtpVerified
                              ? Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.green,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.check_circle,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                    SizedBox(width: 8),
                                    CustomText(
                                      text: "Phone Verified".tr,
                                      color: Colors.white,
                                      fontSize: FontConstants.font_12,
                                      weight: FontWeightConstants.medium,
                                    ),
                                  ],
                                ),
                              )
                              : CustomText(
                                text:
                                    "Time remaining:".tr +
                                    " ${_formatTime(_countdown)}",
                                fontSize: FontConstants.font_12,
                                color:
                                    _countdown < 60
                                        ? Colors.red
                                        : context.textSecondaryColor(
                                          Colors.grey[600]!,
                                        ),
                              ),
                    ),
                  ],

                  !isRegularUser
                      ? Container(
                        child: Consumer<UserViewModel>(
                          builder: (context, provider, child) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                UIHelper.verticalSpaceMd,
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  children: [
                                    CustomText(
                                      text: "Specialties".tr,
                                      fontSize: FontConstants.font_14,
                                      weight: FontWeightConstants.medium,
                                      // color: greyColor,
                                    ),
                                    Padding(
                                      padding: EdgeInsets.only(left: 3.0.sp),
                                      child: CustomText(
                                        text: '*',
                                        fontSize: FontConstants.font_14,
                                        weight: FontWeightConstants.medium,
                                        color: Colors.red,
                                      ),
                                    ),
                                  ],
                                ),
                                UIHelper.verticalSpaceSm5,
                                CustomText(
                                  text:
                                      "Select your areas of expertise. (Multiple selections allowed)"
                                          .tr,
                                  fontSize: FontConstants.font_12,
                                  height: 1.33,
                                  color: context.textSecondaryColor(
                                    Color(0xFF6A7280),
                                  ),
                                ),
                                UIHelper.verticalSpaceMd,
                                CustomText(
                                  text: "Fortune Telling".tr,
                                  fontSize: FontConstants.font_14,
                                  weight: FontWeightConstants.medium,
                                  // color: greyColor,
                                ),
                                UIHelper.verticalSpaceSm,
                                // Replace your existing Wrap(...) with this GridView builder
                                provider.texnomyData == null
                                    ? Container()
                                    : CategoryGrid(
                                      categories:
                                          provider
                                              .texnomyData!
                                              .fortune
                                              .categories,
                                      selected: selectedFortunes,
                                      labelBuilder:
                                          (c) =>
                                              c.name, // how to get display text
                                      primaryColor: primaryColor,
                                      onSelected: (c) {
                                        setState(() {
                                          if (selectedFortunes.contains(c)) {
                                            selectedFortunes.remove(c);
                                          } else {
                                            selectedFortunes.add(c);
                                          }
                                        });
                                      },
                                    ),

                                UIHelper.verticalSpaceMd,
                                UIHelper.verticalSpaceSm,

                                CustomText(
                                  text: "psychological counseling".tr,
                                  fontSize: FontConstants.font_14,
                                  weight: FontWeightConstants.medium,
                                  // color: greyColor,
                                ),
                                UIHelper.verticalSpaceSm,

                                // Replace your existing Wrap(...) with this GridView builder
                                provider.texnomyData == null
                                    ? Container()
                                    : CategoryGrid(
                                      categories:
                                          provider
                                              .texnomyData!
                                              .counseling
                                              .categories,
                                      selected: selectedCounslings,
                                      labelBuilder:
                                          (c) =>
                                              c.name, // how to get display text
                                      primaryColor: primaryColor,
                                      onSelected: (c) {
                                        setState(() {
                                          if (selectedCounslings.contains(c)) {
                                            selectedCounslings.remove(c);
                                          } else {
                                            selectedCounslings.add(c);
                                          }
                                        });
                                      },
                                    ),

                                UIHelper.verticalSpaceMd,
                              ],
                            );
                          },
                        ),
                      )
                      : const SizedBox.shrink(),

                 // UIHelper.verticalSpaceMd,
                  _buildTermsAgreement(),

                 // SizedBox(height: 20),
                  CustomButton(() async {
                    UIHelper.hideKeyboard(context);
                    // Check phone verification if phone registration is enabled
                    final settingProvider = context.read<SettingProvider>();
                    final identityProvider =
                        context.read<IdentityVerificationProvider>();
                    final identityRequired = _useIdentity(settingProvider);
                    if (identityRequired) {
                      if (!identityProvider.isVerified) {
                        UIHelper.showBottomFlash(
                          context,
                          title: "",
                          message: "Please verify your identity first".tr,
                          isError: true,
                        );
                        return;
                      }
                    } else if (settingProvider.isPhoneRegistrationEnabled) {
                      if (isRegularUser && !isOtpVerified) {
                        UIHelper.showBottomFlash(
                          context,
                          title: "",
                          message: "Please verify your phone number first".tr,
                          isError: true,
                        );
                        return;
                      }

                      if (phone.text.isEmpty && isRegularUser) {
                        UIHelper.showBottomFlash(
                          context,
                          title: "",
                          message: "Enter Phone".tr,
                          isError: true,
                        );
                        return;
                      }
                    }

                    // Check email if email registration is enabled
                    if (settingProvider.isEmailRegistrationEnabled &&
                        email.text.isEmpty) {
                      UIHelper.showBottomFlash(
                        context,
                        title: "",
                        message: "Please enter email".tr,
                        isError: true,
                      );
                      return;
                    }

                    if (!formKey.currentState!.validate()) {
                      return;
                    }

                    // Check if passwords match
                    if (password.text != cpassword.text) {
                      UIHelper.showBottomFlash(
                        context,
                        title: "",
                        message: "Passwords do not match".tr,
                        isError: true,
                      );
                      return;
                    }

                    // Check if counselor has selected specialties
                    if (!isRegularUser &&
                        selectedFortunes.isEmpty &&
                        selectedCounslings.isEmpty) {
                      UIHelper.showBottomFlash(
                        context,
                        title: "",
                        message: "Please select at least one specialty".tr,
                        isError: true,
                      );
                      return;
                    }

                    // Terms agreement required for both regular users and counselors
                    if (!_isChecked) {
                      UIHelper.showBottomFlash(
                        context,
                        title: "",
                        message: "Please agree to the Terms of Service".tr,
                        isError: true,
                      );
                      return;
                    }

                    // Handle registration based on user type
                    if (isRegularUser) {
                      // Direct registration for regular users
                      await _registerUser();
                    } else {
                      // Navigate to document registration for counselors with registration data
                      Get.to(
                        DocumentRegistrationScreen(),
                        arguments: {
                          'name': nameController.text.trim(),
                          'nickName': nameController.text.trim(),
                          'email': email.text.trim(),
                          'phone':
                              identityRequired
                                  ? identityProvider.identity!.phone
                                  : _e164PhoneNumber(),
                          'country_code': identityRequired ? '82' : null,
                          'country_iso2': identityRequired ? 'KR' : selectedIso2,
                          'verification_token':
                              identityRequired
                                  ? identityProvider.identity!.token
                                  : null,
                          'password': password.text,
                          'passwordConfirmation': cpassword.text,
                          'category_id': [...selectedFortunes.map((f) => f.id)],
                          'taxonomie_id': [
                            ...selectedCounslings.map((c) => c.id),
                          ],

                          // 'specialties': [
                          //   ...selectedFortunes.map((f) => f.id),
                          //   ...selectedCounslings.map((c) => c.id),
                          // ],
                        },
                      );
                    }
                  }, text: "Sign Up".tr),
                  UIHelper.verticalSpaceMd,
                  InkWell(
                    onTap: () {
                      Get.off(SignInScreen());
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CustomText(text: "Already have an account?".tr),
                        UIHelper.horizontalSpaceSm,
                        CustomText(
                          text: "Login".tr,
                          fontSize: FontConstants.font_14,
                          weight: FontWeightConstants.medium,
                        ),
                      ],
                    ),
                  ),
                  if (context.watch<SettingProvider>().hasAnySocialLogin) ...[
                    UIHelper.verticalSpaceL,
                    orDivider("Quick Sign Up".tr),
                    UIHelper.verticalSpaceSm,
                    CustomSocialbuttons(isRegularUser: isRegularUser),
                  ],

                  UIHelper.verticalSpaceMd,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTermsAgreement() {
    return Container(
      margin: EdgeInsets.only(top: 4.h, bottom: 4.h),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Agree row — whole row toggles checkbox
          InkWell(
            onTap: () {
              setState(() {
                _isChecked = !_isChecked;
              });
            },
            borderRadius: BorderRadius.vertical(top: Radius.circular(12.r)),
            child: Padding(
              padding: EdgeInsets.fromLTRB(10.w, 10.h, 12.w, 10.h),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22.w,
                    height: 22.w,
                    child: Checkbox(
                      value: _isChecked,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      side: const BorderSide(color: hintColor, width: 1.4),
                      activeColor: primaryColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4.r),
                      ),
                      onChanged: (val) {
                        setState(() {
                          _isChecked = val ?? false;
                        });
                      },
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Text(
                      'I agree to the Terms of Service and Privacy Policy'.tr,
                      style: TextStyle(
                        fontSize: FontConstants.font_13,
                        color: darkGrey,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Divider(height: 1, thickness: 1, color: borderColor),
          // Full-width policy rows — easy to tap, clear hierarchy
          _buildPolicyRow(
            label: 'Terms of Service'.tr,
            onTap: () => context.read<SettingProvider>().launchTermsPolicy(),
          ),
          Divider(height: 1, thickness: 1, color: borderColor.withValues(alpha: 0.7)),
          _buildPolicyRow(
            label: 'Privacy Policy'.tr,
            onTap: () => context.read<SettingProvider>().launchPrivacyPolicy(),
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildPolicyRow({
    required String label,
    required VoidCallback onTap,
    bool isLast = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: isLast
            ? BorderRadius.vertical(bottom: Radius.circular(12.r))
            : BorderRadius.zero,
        child: SizedBox(
          height: 48.h,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: FontConstants.font_13,
                      color: primaryColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20.sp,
                  color: hintColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
