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
- The form must stay consistent with `docs/privacy/index.html`. The app now
  makes one network call (an HTTPS GET of a public JSON manifest to check for
  updates). That still collects nothing, so "collects no data / shares no data"
  stays the honest answer; the policy names GitHub as the only host that sees
  the request. Any call that sends something about the person changes this form
  and the policy first.

## 6. Store settings he must confirm

- **Privacy policy URL**: `https://darkstore-eg.github.io/sakinah/privacy/`
  (GitHub Pages, this repo).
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
  release asset).
- The first upload enrols the app in **Play App Signing**: Google generates and
  holds the app signing key; our keystore is only the upload key.
- Compare the upload certificate SHA-256 shown in Play Console -> App integrity
  with ours: `64:B6:EB:A4:10:D4:F3:78:E5:D7:F1:67:85:22:18:17:99:80:31:C2:3D:A3:B0:D6:E5:1B:F4:B0:77:73:90:B9`.
  If it does not match, stop and tell us before releasing anything.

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

## Merge steps - required, in this order

The Play work lives on `instinct2/play-prep`. It must not land before
`fix/usable-app` (city picker, clock format, working navigation, qibla compass),
and these steps are part of shipping, not cleanup:

1. Merge `fix/usable-app` into `main`.
2. Merge `instinct2/play-prep` on top. No conflict is expected: that branch
   touches `AndroidManifest.xml`, the launcher icons and `res/values/colors.xml`
   under `apps/mobile/android/`, while this branch touches only
   `apps/mobile/android/app/build.gradle.kts` and adds
   `key.properties.example`; neither touches the other's files, and no other
   branch changes `build.gradle.kts` at all.
3. **Switch GitHub Pages to `main` + `/docs`** (Settings -> Pages). Until this
   is done the policy URL is served from the branch and dies with it.
4. **Add `main` to the `aab` workflow's push trigger** (`.github/workflows/aab.yml`).
   Today it only runs on `instinct2/play-prep` and on manual dispatch, so
   without this step a merged `main` never produces a bundle.
5. **Rebuild the bundle from the merged `main` commit** and record which commit
   it came from. The bundle verified during preparation was built from `main`
   at `ece42b9`, before the city picker, clock format, navigation and compass:
   it proves the signing pipeline, it is not the shipping bundle.
6. **Regenerate the screenshots from the merged tree.** The ones in
   `store/assets/` were captured from `main` before the clock format changed to
   12-hour with Arabic-Indic digits, so they show a display the app no longer
   produces. Do not put them in the listing until they are replaced.
7. Then do steps 1-8 above in Play Console.

## What is already done and does not need him

- Upload keystore generated; password in his Instinct vault; keystore in the
  repo's Actions secrets (`UPLOAD_KEYSTORE_BASE64`, `UPLOAD_STORE_PASSWORD`,
  `UPLOAD_KEY_ALIAS`).
- Gradle signs release builds with the upload key when `key.properties` exists.
- `.github/workflows/aab.yml` builds and signs the bundle, prints size + sha256 +
  signer, and attaches it to a release.
- Icon 512x512 and feature graphic 1024x500 (the same crescent the launcher
  icons now use). The two phone screenshots are provisional until step 6.
- Arabic listing copy (title / short / full description).
- Privacy policy page, hosted on GitHub Pages.
