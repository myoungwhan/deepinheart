# Bootpay age / identity verification (KCP)

## Purpose
Korean sign-ups (country code 82) can be forced through Bootpay identity verification (PG `KCP`, SDK method). It replaces Firebase phone OTP, blocks under-19 users and prevents one person from creating several accounts (CI/DI).

## Admin
Admin → Settings → Payment Methods → **Age Verification (Bootpay)**:
- Switch ON/OFF (`age_verification_enabled`). OFF = the old Firebase OTP flow, unchanged.
- **App ID** (`bootpay_app_id`): public, used by the SDK in the app.
- **REST App ID** + **Private Key**: server only, never returned by `/settings` (blank private key on save keeps the old one).

## Flow
1. App (ON + Korea selected) opens the Bootpay sheet: `Bootpay().requestAuthentication`, `pg: 'KCP'`, `method: '본인인증'` → `receipt_id`.
2. App calls `POST /api/identity/verify {receipt_id}`. The server gets a token from Bootpay and calls `GET /v2/certificate/{receipt_id}` (status 12 = complete). Never trusts the app.
3. Server checks: age ≥ 19 (`403 underage`), CI/DI unused (`409 duplicate_identity`). Returns a 15-min `verification_token` plus name, phone, birth date, gender.
4. App fills and locks those fields. `POST /api/register` sends only `verification_token` (+ `country_code=82`); the server takes name, phone, birth, gender from the token, stores HMAC hashes of CI/DI, and consumes the token.

Applies to both users and counselors.

## Errors → app messages
| Code | HTTP | UI |
|---|---|---|
| `underage` | 403 | "Members under 19 years old cannot register." |
| `duplicate_identity` | 409 | "This identity is already registered." |
| `verification_failed` | 422 | generic failure |
| `verification_required` (register) | 422 | verify again (token missing/expired) |
| cancelled / timeout | – | cancelled / network message |

## Deploy (no SSH)
Upload via cPanel File Manager: migrations `2026_10_21_000001_*` and `2026_10_21_000002_add_identity_verification.php`, changed controllers/services/views/lang, `routes/api.php`, `public/run_usd_migration_once.php`. Open `…/run_usd_migration_once.php?key=DeepUsdFix2026`, then delete the file. Finally paste Bootpay keys in Admin.

## QA matrix
OFF (OTP unchanged) · ON + non-Korea (OTP) · ON + Korea success (fields locked, register works) · under 19 · duplicate DI · cancel/close sheet · forged/expired token · no internet · phone-registration disabled + ON.

## Notes
- Removed unused `lite_rolling_switch` (its `intl` pin conflicted with `bootpay`); `intl` moved to 0.19.
- iOS: Bootpay may require URL scheme / ATS entries (see package README) for carrier apps.
- Old app builds that do not send `country_code`/token bypass the gate; raise the minimum supported version when enabling.
