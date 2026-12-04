/// Central configuration for social login SDK keys.
///
/// Paste your keys here after creating apps in each developer console.
/// See [docs/social-login-setup.md] for step-by-step instructions.
abstract final class SocialAuthConfig {
  // ---------------------------------------------------------------------------
  // Kakao — https://developers.kakao.com/
  // App → 앱 키 → Native app key / JavaScript key
  // Also update AndroidManifest.xml + Info.plist URL scheme: kakao{NATIVE_KEY}
  // ---------------------------------------------------------------------------
  static const String kakaoNativeAppKey = 'YOUR_KAKAO_NATIVE_APP_KEY';
  static const String kakaoJavaScriptAppKey = 'YOUR_KAKAO_JAVASCRIPT_APP_KEY';

  // ---------------------------------------------------------------------------
  // Facebook — https://developers.facebook.com/
  // App → Settings → Basic → App ID + Client token
  // Also update android/.../res/values/strings.xml (facebook_app_id, etc.)
  // ---------------------------------------------------------------------------
  static const String facebookAppId = 'YOUR_FACEBOOK_APP_ID';
  static const String facebookClientToken = 'YOUR_FACEBOOK_CLIENT_TOKEN';
  static const String facebookDisplayName = 'Deepinheart';

  // ---------------------------------------------------------------------------
  // Naver Login — https://developers.naver.com/apps/
  // Application → Client ID, Client Secret, URL scheme (e.g. deepinheartnaver)
  // Also update strings.xml + Info.plist Nid* keys
  // ---------------------------------------------------------------------------
  static const String naverClientId = 'YOUR_NAVER_CLIENT_ID';
  static const String naverClientSecret = 'YOUR_NAVER_CLIENT_SECRET';
  static const String naverClientName = 'Deepinheart';
  /// URL scheme registered in Naver console (must match Info.plist / URLTypes)
  static const String naverUrlScheme = 'deepinheartnaver';

  static String get kakaoUrlScheme => 'kakao$kakaoNativeAppKey';

  static bool _isConfigured(String value) {
    if (value.isEmpty) return false;
    const placeholders = [
      'YOUR_',
      'HERE',
      'REPLACE',
    ];
    for (final marker in placeholders) {
      if (value.contains(marker)) return false;
    }
    return true;
  }

  static bool get isKakaoConfigured =>
      _isConfigured(kakaoNativeAppKey) && _isConfigured(kakaoJavaScriptAppKey);

  static bool get isFacebookConfigured =>
      _isConfigured(facebookAppId) && _isConfigured(facebookClientToken);

  static bool get isNaverConfigured =>
      _isConfigured(naverClientId) &&
      _isConfigured(naverClientSecret) &&
      _isConfigured(naverUrlScheme);
}
