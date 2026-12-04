# Progress — Deepinheart client

**Last updated:** 2026-05-11

## What works (product-level, inferred from structure)

- **Backend (Laravel):** `deepinheart_backend` provides documented **REST API** (`routes/api.php`, `app/Http/Controllers/Api/`, **28** `Http/Resources`) and **admin panel** (`routes/admin.php`, `app/Http/Controllers/Admin/`, Blade under `resources/views/admin/`). ~**40** Eloquent models under `app/Models/`.
- **App shell:** `main.dart` wires Firebase, notifications, providers, GetX, and theme/locale.
- **End-user flows (screens exist):** auth/splash, home and category/detail flows, counselor detail and booking-related UI, reservations, mypage (profile, coupons, coins, announcements, customer service), calls (Agora- and WebRTC-oriented screens), ratings.
- **Counselor console:** dashboard, chat, consultation management, account/revenue-related tabs under `screens_consoler/`.
- **Infrastructure:** API client, models, payment providers, booking/service/favorites/settings/notification providers, translation and call-related services.

## What needs verification per feature

- Each flow should be validated against **current backend** contract: `deepinheart_backend` **Resources + Api controllers** and Flutter `lib/config/api_endpoints.dart` / `api_client.dart` stay in sync.
- **Regression-prone areas:** payments (Stripe / PayPal / Portone), FCM + local notification permissions, Agora/WebRTC token lifecycle, Kakao/Google/Apple auth on real devices.

## What's left / ongoing (placeholder)

- Track **migration or roadmap** items separately (e.g. repo may contain `V2_MIGRATION_CHECKLIST.md` — align tasks there with this file when relevant).
- Fill in **known bugs** and **tech debt** as they are discovered (bullet list).

## Known issues

- None recorded at Memory Bank creation time. Add bullets here as issues are confirmed (include platform, version, and repro).

## How to keep this file honest

- After a meaningful change: update **What works** or **Known issues**, and bump **Last updated** date.
- Prefer links to tickets/PRs if the team uses them (optional line per item).
