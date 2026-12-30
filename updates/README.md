# updates/

`latest.json` is the manifest the app reads to learn that a newer build
exists. It is written by `.github/workflows/build-apk.yml` in the same run
that publishes the APK, so it cannot describe a release that does not exist.

**Do not hand-edit `latest_version`, `latest_version_code`, `download_url`,
`changelog` or `release_date`**: the next APK release overwrites them. The one
field a human may change is `minimum_supported_version` — raising it makes
the update required instead of optional, and the workflow carries it forward
otherwise. See `docs/UPDATE.md`.

Served at:
<https://raw.githubusercontent.com/darkstore-eg/sakinah/main/updates/latest.json>
