# sakina_update

Update checking against one static JSON manifest, plus the pure decision
logic behind it. No store calls, no silent installs.

- `UpdateManifest` — the manifest this build understands (`tryParse`), with
  the latest version name and code, the APK download URL, the changelog and
  the minimum supported version.
- `ManifestUpdateChecker` — an `UpdateChecker` that reads the manifest
  through an injected `ManifestFetcher` and decides availability.
- `UpdatePolicy` — SemVer 2.0.0 precedence and the required/optional/unknown
  decision, with no I/O at all.
- `UpdateInfo` / `UpdateAvailability` — what the app renders.

Every failure — offline, timeout, non-200, empty body, malformed JSON, a
newer schema than this build knows, a non-HTTPS download link — resolves to
`UpdateAvailability.unknown` inside a `Success`. The check can never throw
into the app, and it never forces an update on data it cannot read.

Android installs by version code, so when the manifest carries one, a build
is only "newer" if its code is strictly higher than the running one.

The manifest is published by `.github/workflows/build-apk.yml` on every APK
release; see `docs/UPDATE.md` for the URL and the fields.
