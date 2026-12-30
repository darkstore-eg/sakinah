# sakina_hadith — قسم الأحاديث النبوية

موديل البيانات، وحالات التحقق، وحزمة بيانات مُصدَّرة بإصدار، والبحث والتصفح،
وواجهة القسم. **لا شبكة، ولا مفاتيح، ولا نص حديث واحد في هذا المستودع.**

## ما هو مبني

| الطبقة | الملف | الحال |
| --- | --- | --- |
| موديل الحديث (كل الحقول المتفق عليها) | `lib/src/hadith.dart` | مبني ومختبر |
| أحكام العلماء كل واحد منسوب لصاحبه | `lib/src/hadith_ruling.dart` | مبني ومختبر |
| حالات التحقق الأربع | `lib/src/verification.dart` | مبني ومختبر |
| ترخيص المصدر داخل الحزمة | `lib/src/licence.dart` | مبني ومختبر |
| صيغة الحزمة + إصدارها + التحقق منها | `lib/src/bundle.dart` | مبني ومختبر |
| استخراج الحديث من الحزمة، الكتب، الأبواب، المختارة | `lib/src/dataset.dart` | مبني ومختبر |
| البحث العربي بدون تشكيل | `lib/src/arabic_text.dart`, `search_index.dart` | مبني ومختبر |
| نص المشاركة | `lib/src/share_text.dart` | مبني ومختبر |
| التخزين (واجهة + ذاكرة + ملف) | `lib/src/store.dart`, `lib/io.dart` | مبني ومختبر |
| التثبيت والاستبدال والحذف | `lib/src/installer.dart` | مبني ومختبر |
| القراءة مع تقرير الأخطاء | `lib/src/loader.dart` | مبني ومختبر |
| الواجهة (بحث، كتب، أبواب، مختارة، محفوظة، تفاصيل، مصدر) | `lib/src/hadith_section.dart`, `hadith_detail_screen.dart`, `widgets.dart` | مبني ومختبر |

## ما ينتظر البيانات الحقيقية

- **لا يوجد أي حديث في التطبيق.** القسم يفتح ويقول «مفيش بيانات أحاديث في النسخة دي».
  هذا هو الحال الصحيح حتى تصل بيانات المصدرين بإذنهما ومراجعتها.
- لا يوجد عميل HTTP لأي من المصدرين: المفتاح ممنوع داخل تطبيق أندرويد، والقرار
  (وسيط بمفتاح على السيرفر، أو حزمة موقّعة، أو اتفاق تضمين) لم يُحسم بعد.
- لا يوجد فتح رابط المصدر في المتصفح: يحتاج إضافة `url_launcher` (قرار ملكية
  `apps/mobile`). الرابط نفسه ظاهر وقابل للتحديد في كل حديث.
- المشاركة تنسخ نص الحديث ومصدره إلى الحافظة، لأن ورقة المشاركة تحتاج إضافة
  (`share_plus`). الشاشة تقول ذلك عند الضغط.
- متطلبات العرض الخاصة بكل مصدر (ما يطلبه كل مصدر عرضه مع الحديث) تُثبَّت عند
  وصول شروطه، لا تُخترع الآن.

## صيغة البيانات

مستند JSON واحد، `schema_version: 1`:

```json
{
  "schema_version": 1,
  "dataset_id": "…",
  "dataset_version": "1.0.0",
  "generated_at": "…",
  "licences": [{ "source_name": "…", "basis": "…", "granted_by": "…",
                 "granted_on": "…", "expires_on": null, "attribution": "…" }],
  "curated_ids": ["…"],
  "records": [{ "id": "…", "arabic_text": "…", "narrator": null,
                "book_name": "…", "chapter_name": null, "hadith_number": "…",
                "hadith_grade": "…", "scholar_name": "…",
                "source_name": "…", "source_url": "https://…",
                "takhrij": null, "language": "ar",
                "verification_status": "VERIFIED",
                "last_verified_at": "…", "rulings": [],
                "text_is_complete": true, "truncation_note": null,
                "content_sha256": "…" }]
}
```

الحقول الاختيارية تبقى `null` ولا تُملأ ببديل. الحقول الزائدة على الموديل
المتفق عليه موجودة لأن قاعدة ملزمة تحتاجها: `rulings` (الأحكام المختلفة كل
واحد منسوب)، `text_is_complete` + `truncation_note` (الاختصار لازم يتقال)،
`content_sha256` (النص ما يتغيّرش بعد التحقق).

قراءة الحزمة صارمة: حقل ناقص أو حقل غير معروف أو قيمة من نوع غلط = الحزمة
مرفوضة، مش قيمة افتراضية.

## التثبيت والحذف

```dart
final installer = HadithInstaller(FileDatasetStore(File('…/hadith.json')));
await installer.install(datasetJson);            // يستبدل الحزمة كلها
await installer.install(datasetJson, allowDowngrade: true);
await installer.remove();                        // الحذف: البيانات تختفي كلها
```

الحزمة تُستبدل ككل ولا تُعدَّل حديثًا حديثًا، لأن الحديث المعدَّل لم يبقَ حديث
المصدر. `install` يرفض إصدارًا أقدم من المثبّت إلا بطلب صريح.

## الاختبارات

```bash
cd packages/hadith && flutter test
```

٨٣ اختبارًا: قواعد الموديل، صيغة الحزمة، استخراج البيانات، البحث، التثبيت
والحذف، نص المشاركة، وواجهة القسم كاملة (بيانات واجهة اصطناعية داخل `test/`
فقط). `test/no_shipped_content_test.dart` يمنع تسريب أي بيانات اختبار إلى
`lib/` أو إلى التطبيق، ويمنع وجود أي عميل شبكة أو مفتاح في الحزمة.
