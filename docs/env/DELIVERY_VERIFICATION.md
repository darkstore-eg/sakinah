# التحقق من التسليم — STEP 1

كل أمر أدناه نُفِّذ فعليًا، والناتج منسوخ كما ظهر.

## 1) Git bundle

```
$ git bundle create sakina-phase00-step1.bundle --all
```
الناتج: ملف بحجم **92,886 بايت**.

```
$ git bundle verify sakina-phase00-step1.bundle
The bundle contains these 2 refs:
c592770e56e69c6be1abcdc91c599e7d46aabe74 refs/heads/main
c592770e56e69c6be1abcdc91c599e7d46aabe74 HEAD
/tmp/deliver/sakina-phase00-step1.bundle is okay
The bundle records a complete history.
```

```
$ git bundle list-heads sakina-phase00-step1.bundle
c592770e56e69c6be1abcdc91c599e7d46aabe74 refs/heads/main
c592770e56e69c6be1abcdc91c599e7d46aabe74 HEAD
```

اختبار استنساخ فعلي:
```
$ git clone sakina-phase00-step1.bundle /tmp/bundletest
HEAD: c592770 env: reproducible bootstrap script and path/durability notes
branches: * main  remotes/origin/HEAD -> origin/main  remotes/origin/main
tracked files: 91
```

## 2) ZIP نظيف

أُنشئ بـ`git archive` من الـcommit، فلا يحتوي إلا الملفات المتعقَّبة في Git.
هذا يضمن غياب `.git` و`local.properties` و`*.iml` و`.kotlin` ومخرجات البناء،
لأنها كلها في `.gitignore` وغير متعقَّبة.

```
$ git archive --format=zip -9 --prefix=sakina/ -o sakina-phase00-step1-clean.zip HEAD
```

فحص المحتوى برمجيًا:
```
entries: 141
forbidden entries found: NONE
```
(عدد 141 = 91 ملفًا + 50 مجلدًا)

ملفات Gradle محفوظة:
```
sakina/apps/mobile/android/app/build.gradle.kts
sakina/apps/mobile/android/build.gradle.kts
sakina/apps/mobile/android/gradle.properties
sakina/apps/mobile/android/gradle/wrapper/gradle-wrapper.properties
sakina/apps/mobile/android/settings.gradle.kts
```

## 3) قائمة الملفات

`FILELIST.txt` — 91 سطرًا، ناتج `git ls-files` على HEAD.

## 4) التحقق من البناء (منفَّذ سابقًا، نفس الكود)

```
$ cd apps/web && flutter build web --release
✓ Built build/web                                   (40 MB)

$ cd apps/mobile && flutter build apk --debug
✓ Built build/app/outputs/flutter-apk/app-debug.apk (158,054,996 bytes)
```

## 5) ملفات لم تُلمس

`apps/mobile/pubspec.yaml` و`apps/mobile/lib/main.dart` و`apps/web/pubspec.yaml`
و`apps/web/lib/main.dart` — مولَّدة بـ`flutter create` ولم تُعدَّل بعد التوليد.
ملكيتها تنتقل إلى AHMED MUSE DEV.
