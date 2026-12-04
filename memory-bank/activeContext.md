# Active context

**Last updated:** 2026-05-11 (Memory Bank + backend linkage)

## Current focus

- **Bootstrap:** Memory Bank documents the Flutter client **and** the linked **Laravel** backend (`deepinheart_backend`) for API + admin work.
- **Awaiting next task** from the team (client screen/bug, API contract, or backend/admin change).

## Recent changes (repo-level)

- Memory Bank: added **`memory-bank/backendContext.md`**; core files updated with backend paths and cross-repo workflow.
- **Cursor rules** (`.cursor/rules/deep-project-rules.mdc`): expanded with `deepinheart_backend` `app/` map and cross-repo editing rules.
- Ongoing work elsewhere in the repo may be extensive (large git dirty tree per environment); treat **git status** as the source of truth for uncommitted work.

## Next steps

1. Pick the next concrete deliverable (e.g. a bug ID, screen name, or API behavior).
2. After implementation, run **update memory bank** (or ask the assistant to refresh) so this file and `progress.md` stay accurate.

## Active decisions / considerations

- **State management split:** `provider` for app state; **GetX** for navigation, theme hooks, localization — do not introduce a third global state pattern without discussion.
- **API surface:** keep call sites in viewmodels/services, not in widgets.
- **Secrets:** never commit real API keys; use existing config patterns and local overrides per `docs/SETUP_GUIDE.md`.

## Blockers

- None recorded for Memory Bank setup.
