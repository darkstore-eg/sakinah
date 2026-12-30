# What only Ahmed can do (Google Play)

Everything in this repo is ready: the upload key, the signed-bundle workflow, the
icon and feature graphic, the Arabic listing, the privacy policy and the
screenshots. The steps below need his name, his identity, his card or his
account, so they cannot be done for him. Facts below are from Google's own Play
Console Help pages (fetched 30 Dec 2026).

## 1. Create the developer account - US$25, one time

- Play Console (play.google.com/console) -> sign in with the Google account that
  should own the app.
- Pay the **US$25 one-time registration fee** with a credit or debit card. This
  is the only money Google charges to publish a free app; there is no renewal.
- The card and the government ID must be **in his legal name**. Google says a
  mismatched or invalid ID/card means no refund.

## 2. Identity verification - days, not minutes

- Upload a government ID (national ID or passport) in his legal name, plus the
  address and phone details Google asks for.
- Google reviews this by hand. It typically takes a few days and there is no
  guaranteed window; the account cannot publish until it passes.
- The developer name he enters is **public** on the listing.

## 3. Verify an Android device (personal accounts only)

- Personal accounts must verify access to an Android device through the Play
  Console mobile app (sign in on the phone he will manage the app from).

## 4. Content rating questionnaire (IARC)

- Play Console -> Policy -> App content -> Content rating. It asks about
  violence, sexuality, language, drugs, gambling, user interaction, ads, and
  whether the app shares location or personal data.
- For SAKINA the honest answers are: no ads, no user-generated content, no
  sharing of location or personal data, no purchases. The result is a rating
  certificate that Google attaches to the listing.
- Must be done in his account; the answers are his declaration.

## 5. Data safety form

- Play Console -> App content -> Data safety. Suggested answers, matching the
  app and the privacy policy: **collects no data, shares no data**, no data
  types selected, "data is not collected" for every category, no tracking, no
  ads.
- The app's network use today is two things, both read-only and neither sending
  anything about the person: one HTTPS GET of a public JSON manifest to check
  for an update, and streaming Quran recitation audio from MP3Quran
  (`mp3quran.net`, `cdn.mp3quran.net`). Those hosts see the request, as any web
  request is seen, and nothing about the user is sent with it. So "collects no
  data / shares no data" stays the honest answer, and the policy names both
  hosts. Any call that sends something about the person changes this form and
  the policy first.
- The manifest check is what the INTERNET permission is for. The only other
  permissions in the merged release manifest are `VIBRATE` and the standard
  Flutter set; `POST_NOTIFICATIONS` arrives with the adhan section, and this
  form still says "no data collected" then, because a local notification
  collects nothing. Update the policy's permission line at that point, not this
  form.

## 6. Store settings he must confirm

- **Privacy policy URL**: `https://darkstore-eg.github.io/sakinah/privacy/`
  (GitHub Pages, this repo, source `main` + `/docs`).
- **Contact email**: sakina.app.su@gmail.com (support + privacy contact).
- **App category**: Lifestyle (or "Books & Reference" if he prefers).
- **Ads**: "No ads".
- **App access**: "All functionality is available without special access" - the
  app has no login.
- **Target audience**: all ages; the app is not designed for children
  specifically, and it collects nothing.
- **News app / government app / financial features / health**: all "no".

## 7. First upload (this is what turns on Play App Signing)

- Upload `app-release.aab` from the `aab` workflow (Actions -> aab -> the run's
  release asset). Build it from the commit that is actually `main` when he
  uploads, and write down that commit next to the size and sha256 the run
  printed.
- The first upload enrols the app in **Play App Signing**: Google generates and
  holds the app signing key; our keystore is only the upload key.
- Compare the upload certificate SHA-256 shown in Play Console -> App integrity
  with ours: `64:B6:EB:A4:10:D4:F3:78:E5:D7:F1:67:85:22:18:17:99:80:31:C2:3D:A3:B0:D6:E5:1B:F4:B0:77:73:90:B9`.
  If it does not match, stop and tell us before releasing anything.
- The bundle is bigger than the download a phone gets: it carries native debug
  symbols and a proguard map under `BUNDLE-METADATA`, which Play strips from the
  delivered APKs. For reference, run 26 (commit `e8ded5a`) is 88,929,438 bytes,
  sha256 `c6c4f3d622a969bf1fefe7e85059c3ca1d3ca6882523d2e2054c860857287ff6`,
  of which about 72 MB is debug symbols, 18 MB the proguard map, 53 MB the three
  ABIs' native libraries and 35 MB assets (the mushaf page images and the Quran
  text). Play's own App Bundle Explorer shows the real per-device download size.

## 8. Closed test with 12 testers for 14 days (the long pole)

Google's rule for **personal** developer accounts created after 13 Nov 2023:
before the app can go to production it must run a closed test with **at least 12
testers opted in continuously for at least 14 days**, then he applies for
production access and answers Google's questions about the test.

So the realistic calendar is: account + verification (days) -> upload -> 14 days
of closed testing -> production access review. Nothing we can do shortens the 14
days.

## 9. Timelines Google gives

- Registration fee: immediate.
- Identity verification: typically a few days, no guarantee.
- First app review: usually a few days, up to about a week; the store listing is
  reviewed at the same time as the first build.
- Later updates: usually reviewed in hours to a couple of days.

## 10. The Play build must not send people to GitHub (policy, known fix)

The app has an in-app update check that today reads
`updates/latest.json` on `main` and, when a newer version exists, offers a
download from **GitHub Releases**. That is fine for the APK we hand out, and it
is not fine for a build distributed on Play: a Play app must not route people
around Play for updates.

The fix is known and needs no app-code change. The manifest URL is a build-time
constant (`SAKINA_UPDATE_MANIFEST` in `apps/mobile/lib/src/update_source.dart`),
so the Play build points it at a second manifest:

1. Add `updates/play.json`: same schema, `latest_version` and
   `latest_version_code` tracking what is live on Play, and `download_url` set
   to `https://play.google.com/store/apps/details?id=com.sakina.sakina_mobile`.
2. In `.github/workflows/aab.yml`, build with
   `--dart-define=SAKINA_UPDATE_MANIFEST=https://raw.githubusercontent.com/darkstore-eg/sakinah/main/updates/play.json`.
3. The APK workflow keeps publishing `updates/latest.json` for the GitHub
   channel; the two manifests never overwrite each other.

Until that lands, do not upload an AAB that still points at
`updates/latest.json` and a GitHub download.

## State of the repo today

Done, and no longer a step for him:

- `fix/usable-app` and `instinct2/play-prep` are merged into `main`. GitHub Pages
  serves `main` + `/docs`, so the policy URL is live.
- `.github/workflows/aab.yml` runs on `main` and on manual dispatch, builds and
  signs the bundle, prints size + sha256 + signer, checks the merged release
  manifest's permissions, and attaches the bundle to an `aab-run-N` release.
- Upload keystore generated (RSA 4096, PKCS12, alias `sakina-upload`, certificate
  above); password in his Instinct vault; keystore in the repo's Actions secrets
  (`UPLOAD_KEYSTORE_BASE64`, `UPLOAD_STORE_PASSWORD`, `UPLOAD_KEY_ALIAS`).
  Gradle signs release builds with the upload key when `key.properties` exists.
- Icon 512x512 and feature graphic 1024x500, both the same crescent the launcher
  icons use.
- Two phone screenshots recaptured from the merged tree
  (`store/assets/01-home.png`, `02-qibla.png`), with the 12-hour clock and
  Arabic-Indic digits the app actually draws.
- Arabic listing copy (title 29/30, short 72/80, full 966/4000) in
  `store/ar/listing.md`, describing only what ships today.

Still to do before the upload:

- Land the remaining sections (Quran palette port, settings, hadith, adhkar) and
  then rebuild the bundle from the final `main`.
- Implement section 10 (the Play manifest), so the uploaded bundle does not
  point at GitHub.

## Ideas, not work yet

- The 604 mushaf page images under `packages/quran/assets/pages/` are about
  33 MB, by far the largest piece of the bundle's assets. If the download size
  ever needs to shrink, WebP for those pages is the first thing to look at.
  Recorded as an idea; nothing is scheduled, and Play does not need it.
