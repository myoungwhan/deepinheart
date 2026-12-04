import 'dart:io';

import 'package:deepinheart/Controller/Viewmodel/userviewmodel.dart';
import 'package:deepinheart/Controller/Viewmodel/setting_provider.dart';
import 'package:deepinheart/Controller/firebasehelper.dart';
import 'package:deepinheart/config/social_auth_config.dart';
import 'package:deepinheart/main.dart';
import 'package:deepinheart/screens/auth/login_View.dart';
import 'package:deepinheart/views/app_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_naver_login/flutter_naver_login.dart';
import 'package:flutter_naver_login/interface/types/naver_login_result.dart';
import 'package:flutter_naver_login/interface/types/naver_login_status.dart';
import 'package:provider/provider.dart';
import 'package:get/get.dart';
import 'package:deepinheart/Controller/Viewmodel/loading_provider.dart';
import 'package:deepinheart/views/ui_helpers.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart' as kakao;

class CustomSocialbuttons extends StatefulWidget {
  final bool isRegularUser;

  const CustomSocialbuttons({Key? key, this.isRegularUser = true})
    : super(key: key);

  @override
  _CustomSocialbuttonsState createState() => _CustomSocialbuttonsState();
}

class _CustomSocialbuttonsState extends State<CustomSocialbuttons> {
  bool isGoogleLogin = false;
  bool isAppleLogin = false;
  bool isFacebookLogin = false;
  bool isKakaoLogin = false;
  bool isNaverLogin = false;

  String get _role => widget.isRegularUser ? 'user' : 'counselor';

  UserViewModel get _userViewModel =>
      Provider.of<UserViewModel>(context, listen: false);

  LoadingProvider get _loadingProvider =>
      Provider.of<LoadingProvider>(context, listen: false);

  /// Shared API completion — same flow as Google (navigate via userDataHandling).
  Future<void> _completeSocialAuth({
    required String socialType,
    required String name,
    required String email,
    required String providerId,
  }) async {
    if (providerId.isEmpty) {
      UIHelper.showBottomFlash(
        context,
        title: '',
        message: 'Unable to read account information. Please try again.'.tr,
        isError: true,
      );
      return;
    }

    _loadingProvider.showLoading();

    final result = await _userViewModel.socialLoginWithAPI(
      name: name.trim().isNotEmpty ? name.trim() : socialType,
      role: _role,
      email: email,
      providerId: providerId,
      socialType: socialType,
    );

    _loadingProvider.hideLoading();

    if (result['success'] == true) {
      return;
    }

    final msg = result['message']?.toString() ?? '';
    if (msg.contains('Social login failed:') && mounted) {
      UIHelper.showBottomFlash(
        context,
        title: '',
        message: msg,
        isError: true,
      );
    }
  }

  void _showNotConfigured(String provider) {
    UIHelper.showBottomFlash(
      context,
      title: '',
      message:
          '$provider login is not configured yet. Add keys in lib/config/social_auth_config.dart'
              .tr,
      isError: true,
    );
  }

  Future<void> _handleGoogleLogin() async {
    try {
      setState(() => isGoogleLogin = true);

      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        return;
      }

      final email = googleUser.email;
      final name =
          googleUser.displayName ??
          (email.contains('@') ? email.substring(0, email.indexOf('@')) : email);

      await _completeSocialAuth(
        socialType: 'google',
        name: name,
        email: email,
        providerId: googleUser.id,
      );
    } catch (error) {
      debugPrint('Google login error: $error');
    } finally {
      if (mounted) setState(() => isGoogleLogin = false);
    }
  }

  Future<void> _handleFacebookLogin() async {
    if (!SocialAuthConfig.isFacebookConfigured) {
      _showNotConfigured('Facebook');
      return;
    }

    try {
      setState(() => isFacebookLogin = true);

      final result = await FacebookAuth.instance.login(
        permissions: ['email', 'public_profile'],
      );

      if (result.status == LoginStatus.cancelled) {
        return;
      }

      if (result.status != LoginStatus.success) {
        UIHelper.showBottomFlash(
          context,
          title: '',
          message: result.message ?? 'Facebook login failed'.tr,
          isError: true,
        );
        return;
      }

      final userData = await FacebookAuth.instance.getUserData(
        fields: 'name,email',
      );

      final providerId = userData['id']?.toString() ?? '';
      final email = userData['email']?.toString() ?? '';
      final name =
          userData['name']?.toString() ??
          (email.isNotEmpty && email.contains('@')
              ? email.substring(0, email.indexOf('@'))
              : 'Facebook User');

      await _completeSocialAuth(
        socialType: 'facebook',
        name: name,
        email: email,
        providerId: providerId,
      );
    } catch (error) {
      debugPrint('Facebook login error: $error');
      if (mounted) {
        UIHelper.showBottomFlash(
          context,
          title: '',
          message: 'Facebook login failed: $error'.tr,
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => isFacebookLogin = false);
    }
  }

  Future<void> _handleKakaoLogin() async {
    if (!SocialAuthConfig.isKakaoConfigured) {
      _showNotConfigured('Kakao');
      return;
    }

    try {
      setState(() => isKakaoLogin = true);

      if (await kakao.isKakaoTalkInstalled()) {
        try {
          await kakao.UserApi.instance.loginWithKakaoTalk();
        } catch (error) {
          if (_isKakaoCancelled(error)) return;
          await kakao.UserApi.instance.loginWithKakaoAccount();
        }
      } else {
        await kakao.UserApi.instance.loginWithKakaoAccount();
      }

      final user = await kakao.UserApi.instance.me();
      final email = user.kakaoAccount?.email ?? '';
      final name =
          user.kakaoAccount?.profile?.nickname ??
          (email.isNotEmpty && email.contains('@')
              ? email.substring(0, email.indexOf('@'))
              : 'Kakao User');

      await _completeSocialAuth(
        socialType: 'kakao',
        name: name,
        email: email,
        providerId: user.id.toString(),
      );
    } catch (error) {
      if (_isKakaoCancelled(error)) return;
      debugPrint('Kakao login error: $error');
      if (mounted) {
        UIHelper.showBottomFlash(
          context,
          title: '',
          message: 'Kakao login failed: $error'.tr,
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => isKakaoLogin = false);
    }
  }

  bool _isKakaoCancelled(Object error) {
    if (error is kakao.KakaoAuthException) {
      final message = error.message?.toLowerCase() ?? '';
      return message.contains('cancel');
    }
    return false;
  }

  Future<void> _handleNaverLogin() async {
    if (!SocialAuthConfig.isNaverConfigured) {
      _showNotConfigured('Naver');
      return;
    }

    try {
      setState(() => isNaverLogin = true);

      final NaverLoginResult loginResult = await FlutterNaverLogin.logIn();

      if (loginResult.status == NaverLoginStatus.loggedOut) {
        return;
      }

      if (loginResult.status != NaverLoginStatus.loggedIn) {
        UIHelper.showBottomFlash(
          context,
          title: '',
          message: loginResult.errorMessage ?? 'Naver login failed'.tr,
          isError: true,
        );
        return;
      }

      final account = loginResult.account ?? await FlutterNaverLogin.getCurrentAccount();
      final email = account.email ?? '';
      final name =
          account.name?.trim().isNotEmpty == true
              ? account.name!.trim()
              : (account.nickname?.trim().isNotEmpty == true
                  ? account.nickname!.trim()
                  : 'Naver User');

      await _completeSocialAuth(
        socialType: 'naver',
        name: name,
        email: email,
        providerId: account.id ?? '',
      );
    } catch (error) {
      debugPrint('Naver login error: $error');
      if (mounted) {
        UIHelper.showBottomFlash(
          context,
          title: '',
          message: 'Naver login failed: $error'.tr,
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => isNaverLogin = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SettingProvider>(
      builder: (context, settingProvider, child) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (settingProvider.isGoogleIntegrationEnabled)
              socilbutton(
                img: AppIcons.googlelogo,
                isLoading: isGoogleLogin,
                onTap: _handleGoogleLogin,
              ),
            if (Platform.isIOS && settingProvider.isAppleIntegrationEnabled)
              socilbutton(
                img: AppIcons.applelogo,
                isLoading: isAppleLogin,
                onTap: () async {
                  setState(() => isAppleLogin = true);
                  try {
                    final services = Services();
                    await services.loginWithApple(context);
                  } catch (e) {
                    debugPrint('Apple login error: $e');
                  } finally {
                    if (mounted) setState(() => isAppleLogin = false);
                  }
                },
              ),
            if (settingProvider.isFacebookIntegrationEnabled)
              socilbutton(
                img: AppIcons.facbooklogo,
                isLoading: isFacebookLogin,
                onTap: _handleFacebookLogin,
              ),
            if (settingProvider.isKakaoIntegrationEnabled)
              socilbutton(
                img: AppIcons.talklogo,
                isLoading: isKakaoLogin,
                onTap: _handleKakaoLogin,
              ),
            if (settingProvider.isNaverIntegrationEnabled)
              socilbutton(
                img: AppIcons.nloginlogo,
                isLoading: isNaverLogin,
                onTap: _handleNaverLogin,
              ),
          ],
        );
      },
    );
  }
}
