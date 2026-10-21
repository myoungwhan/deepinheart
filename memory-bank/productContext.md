# Product context — DeepInHeart

## Why this exists

- Connects users with **counselors** and **fortune-telling / advisory**-style services (multi-category: psychology, tarot, saju, relationship, etc. as reflected in app assets and screens).
- Provides **booking, payments, calls, chat, coupons, notifications, and account** flows typical of a marketplace-style consultation app.

### Server-side product (`deepinheart_backend`)

- **Mobile API (`/api`)** — Sanctum token auth; serves the Flutter client (users/counselors, appointments, messaging, coins/payments, banners, taxonomies, reviews, notifications, etc.).
- **Admin panel (`/admin`)** — Session-based management for operators: users, counselors, content (categories, FAQs, banners), money (payments, settlements, coin histories), consultation monitoring, settings.

## Problems it solves

- **Discovery and booking:** browse counselors/services, slots, reservations.
- **Session delivery:** voice/video (Agora and/or WebRTC paths exist in codebase).
- **Trust and retention:** ratings, favorites, coins/coupons, announcements.
- **Counselor operations:** dashboard, sessions, revenue, consultation management — surfaced via `screens_consoler/`.

## How it should work (UX / product expectations)

- **Two audiences, one app:** role-appropriate navigation (client nav vs counselor console) without duplicating unrelated business logic.
- **Resilient networking:** loading, empty, error, and offline-aware behavior where patterns exist (`connectivity_wrapper`, services).
- **Localized UI:** user-visible strings go through the existing **GetX** localization setup; keys live in `lib/Locales/` (multiple locale files exist — align with project rules for primary supported locales).
- **Functional, not decorative:** forms validate; buttons trigger real provider/API paths when backends exist.

## Experience goals

- **Clarity:** obvious next steps in booking, call, and payment flows.
- **Consistency:** reuse `views/` primitives (buttons, nav bars, text fields, loaders).
- **Performance:** avoid heavy work in `build`; split large widgets.

## Open product questions (fill in as you learn)

- Primary launch markets and **locale priority** (rules mention `en_us` / `ko_kr`; repo contains additional locale files — confirm which are shipped).
- Any **feature flags** or phased rollout for counselor vs client.
