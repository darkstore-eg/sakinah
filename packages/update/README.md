# sakina_update

PHASE 00: **interfaces only.** No network, no store calls, no silent
installs — implementations come in a later phase behind these contracts.

- `UpdateChecker` — decides availability for the running build.
  Offline or missing data yields `UpdateAvailability.unknown`, not an error.
- `UpdateLauncher` — opens the official update destination per platform.
- `UpdateInfo` — version facts mirroring the planned static JSON manifest
  (`latest_version`, `version_code`, `minimum_supported_version`,
  `release_date`, `release_notes`, `platform_urls`).

Platform rules for the future implementation: Android uses Play in-app
updates when suitable, otherwise the official Play listing; iOS opens the
App Store; Web/PWA offers a safe reload. No silent APK installation, ever.
