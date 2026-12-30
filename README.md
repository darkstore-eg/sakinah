# سَكينة | SAKINA

> رحلتك اليومية إلى السكينة.

تطبيق إسلامي مجاني بالكامل، بلا إعلانات وبلا اشتراكات وبلا حسابات إجبارية،
يعمل دون إنترنت في الوظائف التي يمكن توفيرها محليًا.

المنصات المستهدفة: Android · iOS · Web · PWA

---

## حالة المشروع

**PHASE 00 — تأسيس البنية فقط.** لا توجد ميزات منتج منفذة بعد.

## هيكل المستودع

```
sakina/
  apps/
    mobile/          تطبيق Flutter لـ Android و iOS
    web/             تطبيق Flutter للويب و PWA
  packages/          الحزم المشتركة (تُنشأ في الخطوة 2 وما بعدها)
  assets/            fonts · icons · images · audio
  tests/             فحوصات واختبارات قابلة للتشغيل
  scripts/           سكربتات البيئة والبناء
  docs/              env · research · business
```

## البدء

```bash
export PATH="/downloads/flutter/bin:$PATH"
flutter --version        # يجب أن يظهر 3.50.4 / Dart 3.14.4
./scripts/env_check.sh   # فحص البيئة كاملًا
```

قبل أي `dart format` أو `analyze` أو `test`: شغّل `flutter pub get` في كل
`apps/*` و`packages/*` (أو `./scripts/bootstrap_env.sh` مرة واحدة). السبب إن
الأدوات بتاخد language version من `.dart_tool/package_config.json`، ومن غيره
الفورميتر بيرجع لأحدث لغة عند الـSDK ويقول إن ملفات محتاجة تنسيق وهي مش كذلك.
`scripts/analyze.sh` و`scripts/test.sh` بيفشلوا بصوت عالي لو الـpub get ناقص.

## التحديثات

التطبيق بيتوزّع كـAPK، وبيقرا ملف واحد صغير على لينك ثابت عشان يعرف إن فيه
نسخة أحدث: `updates/latest.json`. الملف ده هو المصدر الوحيد لشاشة التحديث،
وبيتكتب من `.github/workflows/build-apk.yml` مع كل ريلز. التفاصيل وسلوك
الفشل في `docs/UPDATE.md`.

## قواعد إلزامية

اقرأ `docs/env/RULES.md` و`docs/env/OWNERSHIP.md` قبل أي تعديل.
أهم قاعدة: **لا تعدّل ملفًا خارج ملكيتك.**

## الملكية في PHASE 00

| الوكيل | الملكية |
| --- | --- |
| Instinct 2 | ملفات البيئة، `scripts/`، `tests/` |
| AHMED MUSE DEV | كل `pubspec.yaml` ونقاط دخول التطبيقات، `packages/` |
| DESIGN | `packages/design_system/` |
| RESEARCH | `docs/research/` |
| BUSINESS | `docs/business/` |
| CUE | `docs/` (توثيق) |
