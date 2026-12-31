# حزم المحتوى والتفسير

التطبيق الأساسي يفضل صغير. الكتب والتفسير اللي مش لازم يكونوا جوه الـAPK
بينزلوا **حزم** من كتالوج واحد على الـCDN، ويتحققوا، ويتثبتوا، ويتشالوا من
غير تحديث التطبيق.

## اللي جوه الـAPK واللي بينزل

| المحتوى | فين | الحجم |
| --- | --- | --- |
| التفسير الميسر (٦٢٣٦ آية) | جوه التطبيق، `assets/tafsir/muyassar.db.gz` | ٧٢٨ ك.ب مضغوط · ٤٫٣ م.ب بعد الفك |
| تفسير السعدي | حزمة `tafsir-saadi` | ٤٫٧٧ م.ب |
| تفسير ابن كثير | حزمة `tafsir-ibn-kathir` | ١٠٫٦ م.ب |
| كتب البحث | حزم `kind: books` (لسه ماتبنّتش) | — |

الميسر هو التفسير الوحيد المدمج، عن قصد: هو اللي بيشتغل من أول فتحة من غير
نت. السعدي وابن كثير بينزلوا لما القارئ يطلبهم، ويقدروا يتمسحوا.

## الكتالوج

ملف واحد: `https://bixel-studio.pages.dev/packs/index.json`
(المصدر في الريبو: `packs/index.json`، بيتكتب بالأداة من ملفات الحزم نفسها).

```json
{
  "schema": 1,
  "updated_at": "2026-12-31",
  "packs": [
    {
      "id": "tafsir-saadi",
      "name": "تفسير السعدي",
      "description": "…",
      "kind": "tafsir",
      "format": "sqlite-gz",
      "version": "1.0.0",
      "size": 4765492,
      "unpacked_size": 49389568,
      "sha256": "b25d7e22…",
      "url": "https://bixel-studio.pages.dev/packs/tafsir-saadi.db.gz",
      "books": [],
      "edition": { "id": "saadi", "name_ar": "تفسير السعدي", "author_ar": "…",
                   "source": "…", "licence": "…" }
    }
  ]
}
```

قواعد القراءة في `pack_catalog.dart`:

- `schema` أحدث من اللي التطبيق بيفهمه → الكتالوج بيترفض كله («حدّث التطبيق»)،
  مش بيتم تخمينه.
- حزمة ناقصة `url` أو `size` أو `sha256` صالح أو `id` → بتتشال هي بس،
  والكتالوج بيفضل شغال. تنزيل ملف مش قادرين نتحقق منه أسوأ من عدم عرضه.
- `url` لازم `https`.
- `id` مكرر → الأول بس.
- قايمة فاضية = إجابة حقيقية، مش خطأ.

## التنزيل والتثبيت

1. التنزيل بيتكتب في `<id>.part` جوه مجلد الحزم.
2. لو النت قطع: الملف الجزئي بيفضل، والضغطة الجاية بتطلب `Range` من مكان
   القطع. سيرفر بيتجاهل الـ`Range` وبيرجع الملف كله → بنبدأ من الأول بدل ما
   نلزق الملف في نفسه.
3. بعد اكتمال البايتات: الحجم لازم يساوي `size`، والبصمة لازم تساوي `sha256`.
   أي اختلاف → الملف بيتشال (مش بيتحفظ) ورسالة واضحة.
4. الفك: `.gz` بتتفك، والملف الناتج لازم يكون قاعدة SQLite سليمة
   (توقيع `SQLite format 3`) وحجمه `unpacked_size` لو الكتالوج قاله.
5. التثبيت في مجلد مؤقت وبعدين إعادة تسمية للمجلد النهائي: نسخة قديمة متثبتة
   ماتتبهدلش لو التثبيت فشل في النص.
6. التسجيل في `packs/registry.json` جنب المجلدات. ده سجل التطبيق، مش الـCDN:
   الحزمة «متثبتة» لأن ملفاتها على الجهاز، فالمكتبة شغالة أوفلاين.

الحالات في الشاشة: مش منزّلة · نزل جزء منها (كمّل) · جاري التنزيل بنسبة ·
بنتحقق · منزّلة · فيها تحديث · فشل (مع رسالة و«جرّب تاني»).

## الـschema — واحد للمدمج وللحزم

```sql
CREATE TABLE meta(k TEXT PRIMARY KEY, v TEXT NOT NULL);
CREATE TABLE edition(
  id TEXT PRIMARY KEY, name_ar TEXT NOT NULL, author_ar TEXT,
  source TEXT, licence TEXT, sort_order INTEGER NOT NULL DEFAULT 0);
CREATE TABLE tafsir(
  edition_id TEXT NOT NULL, sura INTEGER NOT NULL, aya INTEGER NOT NULL,
  text TEXT NOT NULL, PRIMARY KEY(edition_id, sura, aya)) WITHOUT ROWID;
```

`tafsir` مفتاحه `(edition_id, sura, aya)`، فحزمة واحدة تقدر تشيل أكتر من
تفسير، والقراءة استعلام واحد على المفتاح.

**إضافة تفسير رابع = حزمة بنفس الـschema + سطر في الكتالوج.** مفيش كود
بيتغير: `TafsirLibrary` بيقرا جدول `edition` من كل قاعدة بيانات بيفتحها،
والشاشة بتعرض اللي لقيته، وسطر الإسناد في «عن التطبيق» بيتولد من نفس السجل.

## البناء والرفع

```bash
# 1. النص المصدر (ملفات JSON لكل سورة)
python3 tools/content_packs/build_packs.py fetch --slug ar-tafsir-as-saadi --out /tmp/src/saadi

# 2. حزمة
python3 tools/content_packs/build_packs.py pack \
  --source /tmp/src/saadi --edition saadi --name 'تفسير السعدي' \
  --author 'عبد الرحمن بن ناصر السعدي (ت ١٣٧٦هـ)' \
  --source-url 'https://qul.tarteel.ai/resources/tafsir/24' \
  --licence 'نصّ كلاسيكي في الملك العام' \
  --id tafsir-saadi --version 1.0.0 --out dist/tafsir-saadi.db.gz

# 3. الكتالوج من الملفات نفسها (الأحجام والبصمات من الملف، مش مكتوبة بإيد)
python3 tools/content_packs/build_packs.py catalog \
  --base https://bixel-studio.pages.dev/packs \
  --out packs/index.json dist/*.db.gz

# 4. المدمج (الميسر)
python3 tools/content_packs/build_packs.py bundle \
  --source /tmp/src/muyassar --edition muyassar --name 'التفسير الميسر' \
  --out apps/mobile/assets/tafsir/muyassar.db.gz
```

بعد كده: ارفع `dist/*.db.gz` و`index.json` على `https://bixel-studio.pages.dev/packs/`.

## المصادر والترخيص

| التفسير | المصدر | ملاحظات |
| --- | --- | --- |
| الميسر | QUL، مورد ٣٨ | مجمع الملك فهد، منشور للتوزيع المجاني |
| السعدي | QUL، مورد ٢٤ | نص كلاسيكي (ت ١٣٧٦هـ) |
| ابن كثير | QUL، مورد ٢٢ | نص كلاسيكي (ت ٧٧٤هـ) |

بيانات الـAPI نفسها من `github.com/spa5k/tafsir_api` (رخصة المستودع MIT،
والنصوص لها شروطها المنشورة في README المستودع). كل حزمة بتشيل سطر `licence`
جواها، والتطبيق بيعرضه في «عن التطبيق» — مش مكتوب بإيد في الواجهة.

النصوص مش متعدّلة: الأداة بتنسخها كما هي في قاعدة البيانات، وبتتحقق إن
٦٢٣٦ آية موجودة ومفيش نص فاضي.

## اللي لسه

- حزم الكتب (`kind: books`) مبنية في الكود (بحث مدمج مع الأساسي) بس مفيش
  حزمة كتب منشورة بعد.
- رفع الملفات على الـCDN مش من شغل الوكيل اللي بنى النظام.

## التحقق على الملفات الحقيقية

بعد رفع الحزم على `https://bixel-studio.pages.dev/packs/`، شغّل:

```bash
cd packages/content_packs
dart run tool/verify_live_packs.dart
```

بينزل الحزمتين بالكود الحقيقي (نفس `HttpPackGet` و`PackDownloader` و
`PackStore` اللي التطبيق بيستخدمهم)، ويتحقق من الحجم والبصمة، ويفك، ويثبّت،
وبعدين يفتح التفسير من الملفات المتثبتة ويطبع آية عيّنة.

آخر تشغيل (٢٠٢٦-١٢-٣١) على الملفات المرفوعة:

```
catalog: 2 pack(s), schema 1
tafsir-saadi      4765492 بايت → 49389568 بعد الفك
tafsir-ibn-kathir 10591398 بايت → 99221504 بعد الفك
registry: 2 pack(s)
editions: saadi, ibn-kathir
saadi 2:255 → 2401 حرف
ibn-kathir 2:255 → 36633 حرف
```

### ملاحظة على شكل النص في المصدر

السعدي وابن كثير بيشرحوا **مجموعة آيات** مع بعض، والمصدر بيحط نص المجموعة
على كل آية فيها: في سورة الفاتحة نص واحد مكرر على ٧ آيات عند السعدي، وفي
سورة الإخلاص نص واحد على ٤ آيات. عشان كده الشيت بيقول
«النص ده بيشرح الآيات ١–٧» بدل ما يدّعي إنه تفسير الآية لوحدها
(`TafsirLibrary.coveredAyat`). ده استعلام واحد على نفس الفهرس، ومحتاجش أي
تعديل في الملفات المرفوعة.
