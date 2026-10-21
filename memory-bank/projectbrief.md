# Project brief — Deepinheart client

## Identity

- **Repository:** `deepinheart_client_clone` (Flutter package name: `deepinheart`).
- **Product:** DeepInHeart — mobile client for counseling and fortune-telling style services, including a **counselor / console** experience in the same codebase.
- **Backend (sibling repo):** **`deepinheart_backend`** — Laravel 12 monolith: **REST API** for mobile + **web admin panel** (Blade). Not inside this git repo; often opened in the same Cursor workspace.

## Scope (this repo)

- **In scope:** Flutter/Dart app under `lib/`, platform projects (`android/`, `ios/`), assets, client-side config (endpoints, keys wiring — not secret storage), localization strings, client-side integrations (Firebase, payments, calls).
- **Out of scope:** Laravel/PHP source files — those live under **`deepinheart_backend`** (path below).

## Backend location (for agents and humans)

- **Path:** `/Users/macroom/Documents/laravel projects/deep/deep6/deepinheart_backend`
- **API + admin code:** primarily `app/Http/Controllers/Api/`, `app/Http/Controllers/Admin/`, `app/Http/Resources/`, `app/Models/`, plus `routes/api.php` and `routes/admin.php`.
- **Extra Memory Bank:** `memory-bank/backendContext.md` summarizes the backend tree; keep it in sync when API or admin structure changes materially.

## Goals

- Ship a maintainable **dual-surface** app: end-user flows (`screens/`) and counselor tooling (`screens_consoler/`) without splitting the repo.
- Keep **network and domain logic** out of widgets; centralize in `Controller/Viewmodel/` and `Controller/Viewmodel/api_client.dart` (and related services).
- Preserve **consistent UX**: shared components in `views/`, theme/size in `config/`, copy via GetX localization in `Locales/`.

## Non-goals (unless explicitly requested)

- New top-level folders under `lib/` without a strong architectural reason.
- Drive-by large refactors unrelated to the current task.

## Source of truth for engineering conventions

- `.cursor/rules/deep-project-rules.mdc` (always applied).
- `docs/SETUP_GUIDE.md`, `docs/PROJECT_STRUCTURE.md` for run/setup and layout detail.

## How to use this Memory Bank

- At the **start of every task**, read **all** core files in `memory-bank/` (this file plus the other five core files).
- If the task involves **API routes, payloads, auth, or admin behavior**, also read **`memory-bank/backendContext.md`** and the relevant files under `deepinheart_backend/app/` (controllers/resources).
- After significant work or when the user says **update memory bank**, refresh `activeContext.md` and `progress.md` first, then others as needed.
