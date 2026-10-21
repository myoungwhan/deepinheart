# Tech context — Deepinheart client

## Runtime

- **Flutter** application, **Dart SDK** `^3.7.2` (`pubspec.yaml`).
- **Platforms:** Android and iOS (primary); other platforms not emphasized in docs snapshot.

### Backend runtime (sibling repo)

- **Laravel 12**, PHP **8.2+**, MySQL.
- **Auth:** Laravel Sanctum (API), session + `auth:admin` (admin web).
- **Integrations:** Agora (tokens/service), Firebase push, mail/notifications per `app/` and `config/`.
- **Path:** `/Users/macroom/Documents/laravel projects/deep/deep6/deepinheart_backend` — see `memory-bank/backendContext.md` for `app/` breakdown.

## Primary dependencies (non-exhaustive)

| Area | Packages / notes |
|------|------------------|
| State / DI | `provider`, `get` |
| UI / layout | `flutter_screenutil`, `flutter_svg`, `cached_network_image`, `shimmer`, charts (`fl_chart`), rich text / HTML (`flutter_html`, `quill_html_editor_v3`) |
| Networking | `http`, `socket_io_client` |
| Firebase | `firebase_core`, `firebase_auth`, `firebase_messaging`, `cloud_firestore` |
| Local notifications | `flutter_local_notifications` |
| Auth / identity | `google_sign_in`, `sign_in_with_apple`, `flutter_facebook_auth`, `kakao_flutter_sdk_user` |
| Payments | `flutter_stripe`, `flutter_paypal_payment`, `portone_flutter_v2` |
| Realtime calls | `agora_rtc_engine`, `flutter_webrtc` |
| Utilities | `intl`, `shared_preferences`, `uuid`, `connectivity_wrapper`, `permission_handler`, `url_launcher`, etc. |

## Dev setup (short)

- From repo root: `flutter pub get` then `flutter run`.
- Full env (API base URLs, Firebase, Agora, payment keys): **`docs/SETUP_GUIDE.md`**.

## Configuration files (representative)

- `lib/config/api_endpoints.dart` — REST surface.
- `lib/config/payment_config.dart`, `lib/config/paypal_config.dart`, `lib/config/agora_config.dart`, `lib/config/webrtc_config.dart`.
- `lib/firebase_options.dart` — Firebase project wiring (generated).
- **Do not commit** production secrets; use platform-specific injection or local files gitignored per team practice.

## Build / tooling

- **Linting:** `analysis_options.yaml`, `flutter_lints`.
- **Icons:** `flutter_launcher_icons` config in `pubspec.yaml`.

## Known technical constraints

- **Monolith Flutter repo** for client + counselor UI — shared models/providers increase coupling; change APIs carefully.
- **Third-party SDK sensitivity:** Firebase, Agora, Stripe, Kakao, and WebRTC stacks require matching **native** project settings (`android/`, `ios/`).
- **Git dependency:** `interactive_maps_marker` pulled from GitHub — requires network for fresh `pub get` on clean machines.

## Testing

- `flutter_test` in `dev_dependencies`; project-wide test coverage status not summarized here — update when you establish a policy.
