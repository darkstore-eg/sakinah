# تقرير الوكيل — الخطوة 1 / PHASE 00

**1) الاسم والدور**
Ahmed Mohamed Instinct 2 — البيئة وGit والاختبارات.

**2) الملفات التي أنشأها**
- `.gitignore`, `README.md`
- `docs/env/ENVIRONMENT.md`, `docs/env/OWNERSHIP.md`, `docs/env/RULES.md`, `docs/env/PHASE00_INSTINCT2_REPORT.md` (هذا الملف)
- `scripts/env_check.sh`
- سقالة المنصات المولَّدة: `apps/mobile/` (android, ios, lib, test)، `apps/web/` (web, lib, test)
- `apps/mobile/android/gradle.properties` (تعديل بيئة — انظر القسم 7)
- المجلدات الفارغة: `packages/`, `assets/{fonts,icons,images,audio}/`, `tests/`, `docs/{research,business}/`

**3) commit / branch**
الفرع: `main`. الـcommit الأول بعد هذا التقرير.

**4) الأوامر المنفَّذة**
```
flutter --disable-analytics
flutter create --platforms=android,ios --org com.sakina --project-name sakina_mobile apps/mobile
flutter create --platforms=web --org com.sakina --project-name sakina_web apps/web
flutter build web --release            (في apps/web)
flutter build apk --debug              (في apps/mobile)
flutter doctor -v
```

**5) ناتج الأوامر**
منسوخ كما ظهر في `docs/env/ENVIRONMENT.md` القسم 3.

**6) الاختبارات ونتائجها**
لا اختبارات وحدة بعد — البنية فقط. `flutter build bundle --debug` نجح، وهو ما يثبت أن كود Dart يُترجم.

**7) المشاكل**
- نفاد ذاكرة JVM في JetifyTransform → عُطّل jetifier وضُبطت الذاكرة (موثّق).
- فشل عابر في kernel_snapshot لم يتكرر.

**8) الحالة لكل عنصر**
| العنصر | الحالة |
| --- | --- |
| Git repository صالح | DONE |
| هيكل المشروع | DONE |
| Flutter / Dart | DONE (3.50.4 / 3.14.4) |
| Android SDK + build | DONE — `app-debug.apk` مبني فعلًا |
| Web build | DONE — `build/web` مبني فعلًا |
| iOS | **BLOCKED** — لا macOS/Xcode |
| Linux desktop | NOT TESTED — غير مطلوب |
| packages/ | NOT STARTED — ملك AHMED MUSE DEV |
| tests/ | NOT STARTED — بعد وجود الهيكل |
| Design System | NOT STARTED — ملك DESIGN |
| Database | NOT STARTED — قرار Muse DEV |

**9) ما أحتاجه من الوكيل التالي**
AHMED MUSE DEV يستلم: المستودع، السقالة، وبيئة عمل موثّقة جاهزة للبناء.
**ينتقل إليه ملك `apps/*/pubspec.yaml` و`apps/*/lib/main.dart`** — لم أعدّلهما بعد التوليد.

**10) لا ادعاء بلا دليل**
كل حالة DONE أعلاه مبنية على ناتج أمر منسوخ أعلاه، لا على افتراض.
