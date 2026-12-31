# Adhkar section and adhan notifications

Two sections that work with no network at all: the adhkar text ships as an
asset, and the adhan notifications are scheduled on the device from the same
prayer calculation the home screen already uses. Neither one runs on the
first frame.

## 1. Adhkar (packages/adhkar)

### Where the text comes from

The section ships حصن المسلم من أذكار الكتاب والسنة by سعيد بن علي بن وهف
القحطاني, taken from a published digital transcription, not written or
retyped by hand:

| | |
|---|---|
| dataset | `asellam/HisnElMuslim` on GitHub |
| file | `hisn.json` at commit `872764ca013116c905f7fc9c3dc972c27cd37d4a` |
| sha256 of that file | `b30a448ef40184b0422c40bd3c372bf2b25bfb5b0539fd3699e6b4fba9459d80` |
| licence | MIT (© 2021 Abdellah SELLAM) for this transcription |
| shipped asset | `packages/adhkar/assets/adhkar_hisn_almuslim.json` |

The asset keeps the dataset's text, its repeat count (`Count`) and its
reference (`Reference`). The dataset's audio URLs are dropped: this app ships
no audio.

Generation was mechanical: chapter order preserved, one item per dhikr, ids
`<chapter>-<position>`, `meta` block added with the table above. Nothing in
the text was edited, merged or shortened. `packages/adhkar/test/corpus_test.dart`
asserts the shipped asset still parses and still has 133 chapters and 302
adhkar, each with text, a reference and a count of at least one.

### How it was verified

Verification was against two other independent transcriptions of the same
book, plus the shape of the book itself:

* 276 of the 302 items (91%) are found verbatim inside the
  `AhmedElaaserAI/islamic-data-json` corpus after normalising diacritics and
  matching a 60-character window. The rest differ by how items are split and
  how they are vocalised, not by obviously foreign text.
* Repeat counts agree on 176 of the 178 items that match exactly between that
  corpus and this one (99%). The two disagreements are items the other corpus
  splits into two entries.
* The counts present in the shipped file are 1 (262 items), 3 (19), 100 (7),
  10 (6), 7 (3), 4 (2), 33 (2) and 34 (1) — the repeats the book actually
  uses.
* The chapter list runs from أذكار الاستيقاظ من النوم to من أنواع الخير
  والآداب الجامعة, matching the printed structure (the standard edition is
  132 chapters / 267 adhkar; this transcription carries 133 chapters / 302
  items, i.e. it splits some chapters and items more finely).

The texts have been reviewed: the app's owner reports that a religious
reviewer checked them and they came out correct. The section says exactly that
(`مراجعة شرعية: النصوص راجعها مراجع شرعي وطلعت صحيحة.`). The wording names
the reviewer as "a religious reviewer", never as the app or its team: the app
did not review the texts. No reviewer name and no institution are shown,
because none was supplied, and none is implied.

What the review does not replace: knowing where the transcription came from.
The dataset, its commit and its hash stay in `meta` and on the credit card, and
verification above still describes how the transcription was checked against
other transcriptions. The text lives in one JSON file, so a corrected copy is a
file swap and nothing else.

### What the section does

* A list of chapters, each showing how much of it is done today.
* A chapter screen: the Arabic text, the book's reference, the repeat count,
  and a counter. Each tap increments today's count and stops at the book's
  number; a completed dhikr shows "تم".
* Progress is one JSON record in `shared_preferences`
  (`sakina.adhkar.progress.v1`) holding the local date and the taps per dhikr.
  When the date changes the record is dropped, so "the day's progress" is
  today's. A corrupted record is treated as empty rather than crashing.
* The source credit (book, author, dataset, commit, checksum, licence) is
  shown at the top of the section.
* No network call, no audio, no analytics. The asset is parsed lazily, the
  first time the adhkar tab is opened, and memoised.

## 2. Adhan notifications (packages/adhan)

Uses `flutter_local_notifications` 23.2.0 and the `timezone` package. Every
notification is a local, on-device alarm: no push service, no server.

### When a notification fires

For each of Fajr, Dhuhr, Asr, Maghrib and Isha that the user switched on, the
scheduler plans the next **7 days** (5 x 7 = 35 pending notifications, inside
iOS's 64-notification limit) from `sakina_prayer_logic`, using the user's city
and calculation method.

### Daylight saving and city changes

* The UTC offset is resolved **per scheduled date** from the IANA database
  (`tzUtcOffsetMinutes`), at midday of that date, and fed to the prayer
  calculation for that day. A DST transition inside the window therefore
  changes the scheduled wall-clock time correctly instead of using one fixed
  offset for the whole week. Egypt's +2/+3 change is covered by a test.
* Every sync computes a signature over: city id, timezone id, calculation
  method, the on/off state of each prayer, today's date, and the planning
  window. If the signature differs from the stored one, **all** adhan
  notifications are cancelled and re-planned. That covers a new day, a new
  city, a new calculation method, and any switch being flipped. If it matches,
  nothing is scheduled and no plugin work happens, which is what keeps app
  start cheap.
* The notification id is `4100 + prayerIndex * 100 + dayIndex`, so a rebuild
  replaces rather than duplicates.

### Reboot

The plugin re-arms scheduled notifications after a reboot through its
`ScheduledNotificationBootReceiver`, which only works when the app declares
`RECEIVE_BOOT_COMPLETED` and the receiver itself. Both are declared in
`apps/mobile/android/app/src/main/AndroidManifest.xml` (the plugin's own
manifest declares only `POST_NOTIFICATIONS` and `VIBRATE` since v16). The
receiver also handles `MY_PACKAGE_REPLACED`, so an app update does not lose
the schedule. If the schedule is lost anyway, the next app start rebuilds it.

### Android 13+ notification permission

`POST_NOTIFICATIONS` is declared by the plugin's manifest. The app asks for it
**at the moment the user switches a prayer on**, never on first launch. If the
user declines:

* nothing is scheduled, and the sync reports `permission-denied`;
* the switch stays saved (so the choice survives), and the settings screen
  shows one line under the switches saying notifications are blocked, that
  nothing will arrive, and that allowing them in system settings brings it
  back;
* because a denied sync stores no plan signature, the next sync after the
  permission is granted schedules everything rather than believing an empty
  plan is current.

### Exact vs inexact alarms

Scheduling uses `exactAllowWhileIdle` when the OS allows exact alarms, and
`inexactAllowWhileIdle` when it does not — in which case the notification can
arrive a few minutes late. The app declares `SCHEDULE_EXACT_ALARM` (Android
12+) and exposes `requestExactAlarmsPermission()`; the settings note tells the
user when the schedule is inexact. `USE_EXACT_ALARM` is deliberately not used:
Play audits it, and this is a policy decision for the store listing, not
something to take silently.

### iOS

`DarwinNotificationDetails` and the Darwin permission call are wired, but the
iOS build is blocked in this project (no macOS) so the behaviour is
**untested**. Android is the tested target.

### Alarm behaviour

An adhan alert is built to behave like an alarm, not like a message:

* the channel is `Importance.max` with `AudioAttributesUsage.alarm` and
  vibration on;
* the notification carries `AndroidNotificationCategory.alarm` and
  `fullScreenIntent: true`, so the screen wakes and the alert rings with the
  phone locked;
* the manifest declares `USE_FULL_SCREEN_INTENT` (Android 14+ lets the user
  take it back; the notification still arrives, just without waking the
  screen);
* the schedule uses `exactAllowWhileIdle` when the system allows exact alarms,
  and falls back to `inexactAllowWhileIdle` when it does not, so an alert is
  late by minutes rather than missing.

### Sound

Three sounds ship, and the choice is stored with the switches:

* **أذان كامل** — a real recording, `apps/mobile/android/app/src/main/res/raw/
  adhan_full.mp3` (1:26). Aaqib Azeez, CC0 (public domain dedication),
  Wikimedia Commons. CC0 asks for no attribution; the app credits it anyway
  under the version on the settings screen.
* **تنبيه قصير** — `res/raw/adhan_chime.mp3`, synthesised inside the project
  (four bell tones, exponential decay), so it carries no third-party licence.
  This is the default.
* **صامت** — vibration and the full-screen alert, no sound.

`apps/mobile/assets/audio/adhan_28s.wav` is the same recording cut to 28
seconds: iOS refuses a notification sound longer than 30 seconds. It is kept
in the repository but **not** bundled or declared in the pubspec, because this
build has no iOS target; when one exists, declare it and pass it as the Darwin
sound.

Adding another recording is a data change, not a code change: drop the file
into `res/raw/`, add a value to `AdhanSound` in
`packages/adhan/lib/src/preferences.dart` whose `rawResource` is that file
name, add it to `res/raw/keep.xml`, and the channel, the schedule and the
settings list pick it up.

`res/raw/keep.xml` is not optional. The release build shrinks resources, and
a sound the app only names at run time looks unreferenced to the shrinker:
without that file both mp3s are stripped from the APK and the alert arrives
silently. It lists every sound in `AdhanSound`, and it is the only place that
list exists.

Android never changes the sound of a channel that already exists, so the sound
is part of the channel id (`sakina_adhan_<sound>_v2`): changing the sound
creates another channel and re-posts every pending alert on it.

### Permissions the user has to give

The settings screen has a notifications section that shows the real state and
opens the screen that fixes it:

* `POST_NOTIFICATIONS` (Android 13+): asked at the moment the first prayer is
  switched on, and the row says «مقفول» when the answer was no;
* exact alarms: «اسمح» opens the system screen; without it the alerts are
  inexact;
* battery optimisation: «افتح» opens the system screen, which is what a Xiaomi,
  an Oppo or a Samsung needs before it stops killing the app in the background;
* «جرّب إشعار الآن» posts one alert immediately, with the chosen sound, so the
  user can prove it works before Fajr does.

### Start-up cost

`main.dart` loads the adhan preferences and syncs **after** the settings load
completes, and a sync with an unchanged signature does no scheduling work at
all. Every failure in that path is swallowed so a notification problem can
never stop the app from opening. The adhkar asset is not read at startup at
all.

## 3. المسبحة (packages/adhkar/src/tasbih.dart)

عدّاد تسبيح بشاشة واحدة: زر كبير، اهتزاز خفيف (`HapticFeedback.selectionClick`)
مع كل عدة، وتصفير. العدد محفوظ **لكل ذكر على حدة** في
`sakina.tasbih.v1` على نفس `KeyValueStore` بتاع عدّاد الأذكار، فقفل التطبيق
مش بيضيّع العد. الهدف ٣٣ أو ١٠٠ أو بدون؛ بلوغ الهدف بيتقال مرة والعدّ بيكمّل.

## 4. تذكيرا أذكار الصباح والمساء (packages/adhan/src/adhkar_reminder.dart)

- **نفس نظام الإشعارات الموجود**، مش نظام جديد: نفس `FlutterLocalNotificationsGateway`،
  نفس `AdhanNotificationGateway` (اللي اتضاف له `scheduleReminder`)، ونفس
  صلاحيات الإشعارات والمنبه الدقيق. القناة `sakina_adhkar_reminder_v1`
  بأهمية `Importance.high` وصوت الإشعار الافتراضي — تنبيه قراءة، مش منبّه أذان.
- **الوقت:** افتراضيًا بعد الفجر بساعة وبعد العصر بساعة، محسوب من مواقيت
  المدينة على الجهاز، أو وقت ثابت يختاره المستخدم (`customMinutes`).
- **الجدولة:** سبعة أيام قدام زي الأذان، وبتُعاد لما يتغيّر اليوم أو المدينة أو
  طريقة الحساب أو الإعداد (`AdhkarReminderScheduler` بنفس فكرة التوقيع).
- **الضغط على التنبيه** بيحمل `adhkar:morning` / `adhkar:evening`، والتطبيق
  بيفتح قسم الأذكار (حتى لو التطبيق كان مقفول: `launchPayload`).
- **الصفوف** في الإعدادات ← قسم «الأذكار»: سويتش + وقت، وتحته صف «المسبحة».

## Tests

* `packages/adhkar/test`: shipped-corpus assertions (133 chapters, 302 adhkar,
  every item complete, ids unique, repeat counts present), strict-parsing
  refusals, counter behaviour (increment, clamp, day rollover, reset,
  corrupted record, stale record).
* `packages/adhan/test`: preference round trip and signature, planner (7 days,
  sunrise excluded, nothing in the past, times come from the calculation, DST
  offset moves the moment, empty when all off, stable ids), scheduler (no
  work when all off, schedule + one permission request, same-day skip, new day
  rebuild, city change rebuild, method change rebuild, permission denied then
  granted, turning everything off cancels, inexact fallback, the sound is carried into every scheduled alert, a
  sound change reschedules, the test notification uses the saved sound,
  and the two settings screens are reached through the gateway).
