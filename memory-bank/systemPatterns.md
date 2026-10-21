# System patterns — Deepinheart Flutter client

## Full-stack map (client + Laravel backend)

```mermaid
flowchart LR
  subgraph flutter [deepinheart_client_clone]
    UI[screens / screens_consoler / views]
    VM[Controller/Viewmodel]
    AC[api_client + api_endpoints]
    M[Controller/Model]
    SVC[services]
    UI --> VM
    VM --> AC
    VM --> M
    VM --> SVC
    AC --> M
  end
  subgraph laravel [deepinheart_backend]
    RAPI[routes/api.php]
    CAPI[Http/Controllers/Api]
    RES[Http/Resources]
    RADM[routes/admin.php]
    CADM[Http/Controllers/Admin]
    RAPI --> CAPI
    CAPI --> RES
    RADM --> CADM
  end
  AC -->|HTTPS + Sanctum token| RAPI
```

## High-level architecture (Flutter-only zoom)

```mermaid
flowchart LR
  UI[screens / screens_consoler / views]
  VM[Controller/Viewmodel]
  API[api_client + endpoints]
  M[Controller/Model]
  SVC[services]
  UI --> VM
  VM --> API
  VM --> M
  VM --> SVC
  API --> M
```

- **UI:** `lib/screens/` (end users), `lib/screens_consoler/` (counselors), reusable pieces in `lib/views/`.
- **State & orchestration:** `lib/Controller/Viewmodel/` (`ChangeNotifier` + `provider` in `main.dart`).
- **Data shapes:** `lib/Controller/Model/` (`fromJson` / `toJson` style models).
- **Cross-cutting:** `lib/services/` (e.g. call state, WebRTC/signaling, translation, network helpers), `lib/config/` (endpoints, payment, Agora, theme/size).

## GetX vs Provider (mandatory split)

| Concern | Tool |
|--------|------|
| Navigation (`Get.to`, `Get.off`, `Get.back`) | GetX |
| Theme / simple reactive toggles wired through existing controllers | GetX |
| Localization (`LocalizationService`, `Locales`) | GetX |
| App feature state, lists, loading flags, user session driving UI | **Provider** |

## Entry composition

- `lib/main.dart`: Firebase init, FCM + local notifications, Stripe initialization, Kakao SDK, `MultiProvider`, `GetMaterialApp` (or equivalent GetX app wrapper), connectivity wrapper, global navigator key, theme/locale wiring.

## API integration pattern

- Widgets call **viewmodels** or small coordinator methods.
- Viewmodels use **`api_client.dart`** (and config from `lib/config/api_endpoints.dart`) for HTTP.
- Handle **loading / success / empty / error / offline** in the viewmodel layer; UI reflects those states.

### Backend contract source

- **Routes:** `deepinheart_backend/routes/api.php` (prefix `/api`).
- **Handlers:** `deepinheart_backend/app/Http/Controllers/Api/*.php`.
- **Response shape:** matching `deepinheart_backend/app/Http/Resources/*Resource.php` — Dart `fromJson` should follow these fields.
- **Admin / operator features** are **not** in Flutter; they live in `Http/Controllers/Admin/` and Blade views under `resources/views/admin/`.

## UI reuse patterns

- Buttons: prefer `lib/views/custom_button.dart`.
- Nav: `lib/views/custom_nav_bar.dart`, `lib/views/consuler_custom_nav_bar.dart`.
- Text inputs: `lib/views/custom_textfiled.dart`, `lib/views/custom_textfieldphone.dart`.
- Spacing/helpers: `lib/views/ui_helpers.dart`, `lib/views/spacing_helpers.dart` where applicable.
- Colors: prefer shared theme / `views/colors.dart` / `config/theme_data.dart` over ad-hoc literals.

## Calls

- **Agora:** `agora_rtc_engine` + config in `lib/config/agora_config.dart`.
- **WebRTC:** `flutter_webrtc`, `socket_io_client`, services under `lib/services/` (e.g. `webrtc_service.dart`, `signaling_client.dart`).
- Selector or feature flags may exist (`utils/call_engine_selector.dart`) — confirm at implementation time.

## Localization

- Strings: add keys to `lib/Locales/*.dart`, access via GetX localization patterns used elsewhere in the app.
- **Rule doc** names `en_us` / `ko_kr` as primary; repo contains additional locale files — verify which are registered in `main.dart` / locale controller before adding keys only to unused files.

## Documentation inside repo

- Human-oriented setup and structure: `docs/SETUP_GUIDE.md`, `docs/PROJECT_STRUCTURE.md`.
- Cursor rules: `.cursor/rules/deep-project-rules.mdc`.
- Backend deep dive (separate repo): `deepinheart_backend/PROJECT_STRUCTURE_SUMMARY.md`, `SYSTEM_FLOW_AND_RELATIONSHIPS.md`.
- **`memory-bank/backendContext.md`** — condensed backend `app/` map for this workspace.
