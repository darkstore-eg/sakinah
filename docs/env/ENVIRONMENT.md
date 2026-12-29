# تقرير البيئة — PHASE 00 / الخطوة 1
**الوكيل:** Ahmed Mohamed Instinct 2
**التاريخ:** 2026-12-29
**النطاق:** فحص البيئة، تثبيت الأدوات الناقصة، إنشاء المستودع والهيكل.

---

## 1) النظام

| العنصر | القيمة |
| --- | --- |
| نظام التشغيل | Ubuntu 22.04.5 LTS (x86_64) |
| النواة | Linux 7.3.4 |
| المعالج | x86_64 |
| الذاكرة | 1.9 GiB |
| المساحة | 496 GB متاحة |
| المستخدم | sandbox (uid 1000)، **بلا صلاحيات root وبلا sudo** |

> **قيود مهمة:** لا يوجد root، فلا يمكن استخدام `apt install`. كل أداة نُصّبت هنا نُصّبت كملف مضغوط داخل `/downloads` بدون مدير حزم.

---

## 2) الأدوات — الحالة الفعلية

| الأداة | الحالة | الإصدار | المسار |
| --- | --- | --- | --- |
| git | ✓ موجود | 2.34.1 | `/usr/bin/git` |
| node | ✓ موجود | v22.24.0 | `/usr/bin/node` |
| npm | ✓ موجود | 10.9.9 | `/usr/bin/npm` |
| python3 | ✓ موجود | 3.10.12 | `/usr/bin/python3` |
| java (نظام) | ✓ موجود | 11.0.30 | `/usr/lib/jvm/java-11-openjdk-amd64` |
| Chrome | ✓ موجود | 159.0.8154.58 | `google-chrome` |
| **Flutter** | **✗ كان ناقصًا → نُصّب** | 3.50.4 stable | `/downloads/flutter` |
| **Dart** | **✗ كان ناقصًا → نُصّب مع Flutter** | 3.14.4 | `/downloads/flutter/bin/dart` |
| **JDK 17** | **✗ كان ناقصًا → نُصّب** | Temurin 17.0.21.1 | `/downloads/sdk/jdk17` |
| **Android SDK** | **✗ كان ناقصًا → نُصّب** | platform 36 / build-tools 36.0.0 | `/downloads/sdk/android` |

### لماذا JDK 17 وليس 11
المشروع المولَّد يستخدم Android Gradle Plugin **9.3.1** وGradle **9.5.0**، وكلاهما يتطلب Java 17+.
JDK 11 الموجود في النظام غير كافٍ. نُصّب Temurin 17 محليًا، وأي أمر بناء يجب أن يضبط:

```bash
export JAVA_HOME=/downloads/sdk/jdk17
export ANDROID_HOME=/downloads/sdk/android
export ANDROID_SDK_ROOT=/downloads/sdk/android
export PATH="/downloads/flutter/bin:$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$PATH"
```

`flutter doctor` بعد الضبط: **Flutter ✓ · Android toolchain ✓ · Chrome ✓ · Network ✓**

---

## 3) نتائج البناء — أوامر ونواتج فعلية

### Web — **PASS**
```
$ cd apps/web && flutter build web --release
Compiling lib/main.dart for the Web...   62.3s
✓ Built build/web
```
الناتج: `build/web` بحجم **40 MB** (index.html, main.dart.js, canvaskit/, assets/).

### Android — **PASS**
```
$ cd apps/mobile && flutter build apk --debug
Running Gradle task 'assembleDebug'...   87.2s
✓ Built build/app/outputs/flutter-apk/app-debug.apk
```
الناتج: `app-debug.apk` بحجم **158,054,996 بايت (≈151 MiB)**، وهو حجم طبيعي لبناء debug غير مُصغَّر.

### iOS — **BLOCKED**
السبب: لا توجد بيئة macOS ولا Xcode. البناء والتوقيع مستحيلان على Linux.
مجلد `apps/mobile/ios/` مولَّد كسقالة فقط، ولم يُبنَ ولم يُختبر.
**الحالة: BLOCKED — لم يُختبر.**

---

## 4) مشاكل واجهتها أثناء البناء وحلولها

### (أ) نفاد ذاكرة JVM في JetifyTransform
```
Execution failed for JetifyTransform: ... > Java heap space
```
السبب: الصندوق به 1.9 GiB فقط، و`android.enableJetifier=true` يستهلك ذاكرة كبيرة.
الحل: تعطيل jetifier (غير لازم لمشروع AndroidX حديث) وضبط الذاكرة:

`apps/mobile/android/gradle.properties`
```
org.gradle.jvmargs=-Xmx1536m -XX:MaxMetaspaceSize=512m
org.gradle.parallel=false
org.gradle.daemon=false
android.useAndroidX=true
android.enableJetifier=false
android.builtInKotlin=false
android.newDsl=false
```
> آخر سطرين يضيفهما Flutter migrator تلقائيًا؛ يجب عدم حذفهما.

### (ب) فشل عابر في kernel_snapshot
```
Target kernel_snapshot_program failed: Exception
```
لم يتكرر. `flutter build bundle --debug` نجح، وإعادة `flutter build apk --debug` نجحت. يُرجَّح تنازع ذاكرة لحظي مع Gradle.

---

## 5) قيود معروفة للمرحلة القادمة

1. **الذاكرة 1.9 GiB** — أي بناء Android متوازٍ أو release مع R8 قد ينفد من الذاكرة. لا تشغّلوا أكثر من بناء واحد في نفس الوقت.
2. **بلا root** — لا `apt install`. أي أداة جديدة تُنصَّب كملف مضغوط في `/downloads`.
3. **Linux desktop غير مجهز** (لا clang/ninja/GTK) — غير مطلوب لمنصات المشروع.
4. **لا محاكي Android** — لا يوجد KVM ولا مساحة لصورة نظام. الاختبار على جهاز حقيقي أو على Web فقط.
5. **Flutter وJDK وAndroid SDK خارج PATH الافتراضي** — كل سكربت يجب أن يضبط المتغيرات أعلاه. استخدموا `scripts/env_check.sh`.
6. **لا مستودع مشترك** — الوكلاء لا يرون نفس نظام الملفات. التسليم بالترتيب عبر أرشيف/patch.

---

## 6) إعادة إنتاج الفحص

```bash
./scripts/env_check.sh           # يطبع النتيجة
./scripts/env_check.sh --write   # يكتبها في docs/env/env_check_output.txt
```
