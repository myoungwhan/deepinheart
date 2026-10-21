# Backend context — `deepinheart_backend` (Laravel)

**Purpose:** Companion Memory Bank file for the Laravel repo. The six “core” files remain in `memory-bank/`; this file is **required reading** when the task touches API contracts, auth, admin behavior, or server-side business rules.

**Disk path:** `/Users/macroom/Documents/laravel projects/deep/deep6/deepinheart_backend`  
(In multi-root Cursor workspaces the folder often appears as `deepinheart_backend`.)

## Stack

- Laravel **12** (`laravel/framework ^12`), PHP **8.2+**, MySQL  
- **Laravel Sanctum** `^4` — token API auth for mobile (`/api/...`)  
- **Admin guard** — session auth for web admin (`/admin/...`, `App\Models\Admin`)  
- **Agora** — `cyberdeep/laravel-agora-token-generator`, `app/Services/AgoraService.php`, autoloaded `app/Helpers/AgoraRtcTokenBuilder.php`  
- **i18n / UI** — `spatie/laravel-translatable`, `php-flasher/flasher-toastr-laravel` (admin feedback)  
- **Firebase** — push notifications (see `Notifications/`, `Traits/PushNotification.php`, backend docs)  
- **Blade** — admin UI under `resources/views/admin/`

**Housekeeping:** `app/Http/Controllers/Api/AppointmentController copy.php` exists — likely a stray duplicate; confirm before relying on it for routing.

## `app/` map

| Path | Responsibility |
|------|----------------|
| `Http/Controllers/Api/` | REST for Flutter: users/counselors, appointments, messages, payments, banners, categories, taxonomies, reviews, notifications, CS, announcements, settings, home (slots/tokens), hashtags, withdrawals, accounts, services |
| `Http/Controllers/Admin/` | Admin panel: dashboard, users, counselors, categories/subcategories, taxonomies, payments/settlements, consultation monitoring, reviews, banners, FAQs, CS, announcements, hashtags, coin histories, settings, admin accounts, global search |
| `Http/Resources/` | **28** API Resources — JSON shape for each domain (align Dart `fromJson` with these) |
| `Models/` | **~40** Eloquent models (`User`, `Appointment`, `Message`, `Payment`, etc.) |
| `Http/Middleware/` | e.g. `ActiveStatusMiddleware`, `SetLocale`, admin redirects, `TrackAdminActivity` |
| `Traits/` | `ApiResponseTrait`, `WebResponseTrait`, `FileUploadTrait`, `PushNotification` |
| `Services/` | e.g. `AgoraService` |
| `Helpers/` | `helpers.php`, Agora token builder |
| `Mail/`, `Notifications/` | Email and notification classes |

## Routes (source of truth for URLs)

- `routes/api.php` — mobile API base **`/api`**  
- `routes/admin.php` — admin **`/admin`**  
- `routes/web.php` — public web (e.g. redirect to admin login, legal pages)

## Deep docs inside backend repo

- `PROJECT_STRUCTURE_SUMMARY.md` — API + admin overview, directory tree  
- `SYSTEM_FLOW_AND_RELATIONSHIPS.md` — flows and relationships  
- `QUICK_NAVIGATION_GUIDE.md` — navigation aid  

## Flutter alignment

- Client endpoints: `lib/config/api_endpoints.dart`  
- HTTP + parsing: `lib/Controller/Viewmodel/api_client.dart` + `lib/Controller/Model/`  
- When an endpoint or payload changes, update **backend first** (controller + resource + migration), then **Dart models and callers**.
