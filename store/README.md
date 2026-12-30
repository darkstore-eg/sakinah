# Store materials (Google Play)

Everything here is prepared ahead of the first upload. Nothing in this folder is
consumed by the app build.

| Path | What it is |
| --- | --- |
| `ar/listing.md` | Arabic (ar) store listing: title, short description, full description, and what the copy deliberately does not promise. |
| `assets/icon-512.png` | 512x512 app icon for the store listing (full bleed; Play rounds the corners). |
| `assets/feature-graphic-1024x500.png` | 1024x500 feature graphic. |
| `assets/01-home.png`, `assets/02-qibla.png` | Phone screenshots captured from the running app at 1080x1920, not mockups. **Provisional**: captured before the clock format changed to 12-hour with Arabic-Indic digits, so they must be recaptured from the merged tree before they go in the listing. |

The launcher icon inside the app (`apps/mobile/android/app/src/main/res/mipmap-*`)
is a separate asset from the store icon and is not changed here.

## Privacy policy

`docs/privacy/index.html` is published with GitHub Pages
(Settings -> Pages, branch + `/docs`). The URL goes into Play Console under
Store settings -> Privacy policy.

## Signing

Play App Signing: Google holds the app signing key, this repository holds only
the upload key.

- `apps/mobile/android/app/build.gradle.kts` reads `apps/mobile/android/key.properties`
  when it exists and signs release builds with the `upload` key; without it the
  release build falls back to the debug key (not uploadable) so a plain clone
  still builds.
- `key.properties` and the keystore are gitignored. They are never committed.
- CI: `.github/workflows/aab.yml` writes the keystore and `key.properties` from
  repository secrets (`UPLOAD_KEYSTORE_BASE64`, `UPLOAD_STORE_PASSWORD`,
  `UPLOAD_KEY_ALIAS`), builds the bundle, prints its sha256 and signer
  certificate, and deletes the key material from the runner afterwards.
- Losing the upload key does not lose the app: request an upload key reset in
  Play Console (App integrity). The app signing key stays with Google.

## What still needs a human

Developer account, identity verification, the content rating questionnaire, the
data safety form and the first upload need Ahmed's account, his identity and his
payment. See the checklist delivered with this work.
