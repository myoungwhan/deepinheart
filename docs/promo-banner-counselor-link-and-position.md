# Promo banners: counselor link + top/bottom position

## Purpose

Admins can now:

1. Pick **Counselor link** as a banner's Button Action. Tapping the banner (body or button) opens that counselor's profile in the app.
2. Choose whether an image/text/slide banner sits at the **top** of the app home (between the category chips and "Popular Advisors") or at the **bottom** (below the Popular Advisors grid, the old behavior).

## Admin (Laravel)

- Screen: Coupon & Banner Management → Register / Edit banner.
- **App home position** select sits under Exposure Location (`display_position`: `top` | `bottom`, default `bottom`). Popup banners ignore it.
- **Button Action** has a third option `open_counselor`. When selected, a **Counselor ID** input appears below the linked-coupon field.
  - Accepts the Member ID shown in Counselor Management (`CNSLR000012`) or the numeric user id; the datalist suggests approved counselors.
  - Validation rejects ids that are not counselors (`messages.linked_counselor_invalid`).
  - Coupon and external link are cleared for this action; the banner does one thing.
- Files: `app/Http/Controllers/Admin/BannerController.php`, `resources/views/admin/banner_management/{create,edit,index,preview_banner}.blade.php`, partials `display_position_select` and `linked_counselor_field`.

## Schema

Migration `2026_11_02_000001_add_counselor_link_and_display_position_to_advertise_banners`:

| Column | Type | Notes |
|---|---|---|
| `display_position` | string(10), default `bottom` | Existing banners keep the old bottom placement |
| `linked_counselor_id` | unsigned bigint, nullable, indexed | No FK constraint (production is SQLite) |

Production has no SSH: run it via `public/run_banner_migration_once.php?key=…`, then delete that file.

## API

`GET /api/banners` → each advertisement now includes:

- `display_position`: `top` | `bottom`
- `cta_action`: may be `open_counselor`
- `linked_counselor_id`
- `linked_counselor`: full `UserResource` (with categories/taxonomies), same shape as `category-by-counselor`, so the app can open the profile without another request.

## Flutter

- `Advertisement` (`lib/Controller/Model/coupon_banner_model.dart`): `displayPosition`, `linkedCounselorId`, `linkedCounselor`, `isTopPosition`, `opensCounselorProfile`.
- `AdvertisementCtaHandler`: body tap, button tap and legacy `handleTap` all route `open_counselor` to `CounselorDetailScreen`.
  - Counselor source: embedded `linkedCounselor`, else `ServiceProvider.resolveCounselorById` (in-memory lists).
  - `sectionId`: first specialty's section id, else the fortune section.
  - Not found → snackbar "This counselor is not available right now."
- `SectionPromoBanners(position: 'top' | 'bottom')` filters by placement. `null` (category/detail screens) shows all banners, because those screens only have one banner slot.
- `home_screen.dart` renders the top slot before "Popular Advisors" and the bottom slot after the grid.
