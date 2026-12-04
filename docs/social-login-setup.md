# Social Login Setup (Google, Facebook, Kakao, Naver)

All SDK keys live in one Dart file:

- [`lib/config/social_auth_config.dart`](../lib/config/social_auth_config.dart)

After updating keys there, also sync the native files listed below.

## Flow (same for every provider)

1. User taps social button on **Login** or **Sign Up**
2. Native SDK returns `name`, `email` (optional), `provider_id`
3. App calls `POST /api/social-login`
4. On success, app navigates to **Home** (user) or **Dashboard** (counselor)

---

## Google

Already wired via `google_sign_in`. Configure in [Google Cloud Console](https://console.cloud.google.com/):

- Create OAuth client IDs for **Android** (package + SHA-1) and **iOS** (bundle ID)
- Enable Google Sign-In API

No entry in `social_auth_config.dart` required for Google.

---

## Kakao

**Console:** [https://developers.kakao.com/](https://developers.kakao.com/)

1. Create an application
2. Copy **Native app key** and **JavaScript key**
3. Set in `social_auth_config.dart`:
   - `kakaoNativeAppKey`
   - `kakaoJavaScriptAppKey`
4. Enable **Kakao Login** → redirect URI / platform:
   - Android package: `com.deepinheart.deepinheart`
   - iOS bundle ID: your Runner bundle id
5. Request **email** scope in Kakao console (optional but recommended)

**Native sync (must match native key):**

| File | Value |
|------|--------|
| `android/app/src/main/AndroidManifest.xml` | `android:scheme="kakao{NATIVE_KEY}"` |
| `ios/Runner/Info.plist` | URL scheme `kakao{NATIVE_KEY}` |

---

## Facebook

**Console:** [https://developers.facebook.com/](https://developers.facebook.com/)

1. Create app → add **Facebook Login** product
2. Copy **App ID** and **Client token** (Settings → Basic)
3. Set in `social_auth_config.dart`:
   - `facebookAppId`
   - `facebookClientToken`

**Also update these files with the same values:**

| File | Keys |
|------|------|
| `android/app/src/main/res/values/strings.xml` | `facebook_app_id`, `facebook_client_token`, `fb_login_protocol_scheme` (`fb{APP_ID}`) |
| `ios/Runner/Info.plist` | `FacebookAppID`, `FacebookClientToken`, URL scheme `fb{APP_ID}` |

Add Android/iOS platform in Meta console with your package name and bundle ID.

---

## Naver Login

**Console:** [https://developers.naver.com/apps/](https://developers.naver.com/apps/)

1. Register application → **네아로 (Naver Login)** API
2. Copy **Client ID**, **Client Secret**
3. Set URL scheme (example: `deepinheartnaver`) in Naver console
4. Set in `social_auth_config.dart`:
   - `naverClientId`
   - `naverClientSecret`
   - `naverUrlScheme` (must match console)

**Also update:**

| File | Keys |
|------|------|
| `android/app/src/main/res/values/strings.xml` | `client_id`, `client_secret`, `client_name` |
| `ios/Runner/Info.plist` | `NidUrlScheme`, `NidClientID`, `NidClientSecret`, `NidAppName`, URL scheme |

**Android note:** `android:taskAffinity` was removed from `MainActivity` so Naver OAuth callback returns correctly.

**iOS note:** `AppDelegate.swift` handles Naver URL via `NidOAuth.shared.handleURL`. Podfile minimum iOS is **13.0**.

---

## Backend

Endpoint: `POST /api/social-login`

Body:

```json
{
  "name": "User Name",
  "email": "user@example.com",
  "role": "user",
  "provider_id": "123456",
  "social_type": "google|facebook|kakao|naver",
  "fcm_token": "..."
}
```

`email` may be omitted for Kakao/Naver if not granted.

---

## Test checklist

- [ ] Google sign-in (login + sign up)
- [ ] Facebook sign-in (with keys configured)
- [ ] Kakao sign-in (with keys configured)
- [ ] Naver sign-in (with keys configured)
- [ ] Cancel each provider → no error toast
- [ ] Counselor role → lands on counselor dashboard
- [ ] Missing keys → friendly “not configured” message, no crash

---

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| Kakao opens then fails | Check manifest/plist URL scheme matches `kakao{NativeKey}` |
| Facebook “Invalid App ID” | Sync `strings.xml` + `Info.plist` with Meta console |
| Naver stuck on consent screen (Android) | Ensure `taskAffinity` is not set on MainActivity |
| API 422 / user not found | Deploy backend fix for `provider_id` field in `UserController::socialLogin` |
