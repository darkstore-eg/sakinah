# وسيط الإجابة (answer proxy) — Workers AI

المفتاح مش في التطبيق، ومفيش مفتاح موديل أصلاً. التطبيق بيدوّر محليًا، وبيبعت
**السؤال + المقاطع** للوسيط، والوسيط بيكلم **Workers AI** جوه نفس حساب Cloudflare
ويرجّع الجواب بعد فحص الإسناد.

```
التطبيق (بحث محلي)  --POST /answer (x-app-token)-->  Worker  --env.AI-->  Workers AI
```

## ليه Workers AI

- **مفيش مفتاح ولا secret للموديل**: الـbinding `env.AI` بيتصرّف على حساب Cloudflare نفسه.
- **مفيش حساب تاني** ولا كارت.
- الحد المجاني: **10,000 Neuron في اليوم** (بيتصفّر 00:00 UTC) — من
  https://developers.cloudflare.com/workers-ai/platform/pricing/
- Workers Free كمان: 100,000 طلب في اليوم.
- **تحذير**: موديلات معينة محتاجة خطة مدفوعة (`kimi-k2.6`, `glm-5.x`, `deepseek-v4.x`, …).
  الموديل المختار **مش** منهم.

## الموديل

**`@cf/qwen/qwen3-30b-a3b-fp8`** — Qwen3 30B (MoE، بيشغّل ~3B لكل توكن).

ليه: أقوى عربي متعدد اللهجات من بين المتاحين على Workers AI، وبيفهم التعليمات
والـJSON، وحجمه معقول للحد المجاني. البديل الأسرع `@cf/meta/llama-3.1-8b-instruct-fp8-fast`
أخف وأسرع بس عربيته المصري أضعف في تجربتي مع موديلات 8B.

**الرقم اللي يحسم**: أول ما ينشر، الـ20 سؤال هي اللي تقول إذا كان Qwen3 كفاية أو
لازم نغيّر. التغيير سطر واحد (`AI_MODEL` في `wrangler.toml`).

## النشر

```bash
cd worker
npx wrangler login                                  # نفس حساب أحمد (9fcfa789450d5bc64e0db6caef9bf07b)
npx wrangler secret put APP_TOKEN                   # التوكن اللي التطبيق هيبعته (32 حرف عشوائي)
npx wrangler kv namespace create RATE_KV            # اختياري بس مستحسن: المحدد اليومي يعيش
#   حط الـid في wrangler.toml تحت [[kv_namespaces]]
npx wrangler deploy
```

`wrangler.toml` فيه الـbinding:
```toml
[ai]
binding = "AI"
```

بعد النشر: `https://sakinah-answer.upc-ahmed30.workers.dev`

```bash
curl -s https://sakinah-answer.upc-ahmed30.workers.dev/health
curl -s -X POST https://sakinah-answer.upc-ahmed30.workers.dev/answer \
  -H "x-app-token: $APP_TOKEN" -H 'content-type: application/json' \
  -d '{"question":"حكم صلاة الجماعة","passages":[{"n":1,"book":"المجموع","author":"النووي","page":"1644","text":"صلاة الجماعة أفضل","category_label":"فقه"}]}'
```

## العقد (نفس `answer.py` بالحرف)

**الطلب**
```json
{"question": "...", "passages": [{"n":1,"book":"...","author":"...","page":"...","text":"...","category_label":"..."}]}
```

**الرد الناجح**
```json
{"answer": "جواب بجمل كل واحدة فيها [1]", "sources": [{"book":"...","author":"...","page":"...","category_label":"..."}],
 "confidence": 0.72, "dropped_sentences": [], "disclaimer": "ده بحث في كتب، مش فتوى..."}
```

**الرفض**: `{"answer":"", "insufficient": true, "message":"مالقيتش نص...", "sources":[...]}`
**الحكم الشخصي**: `{"answer":"", "personal": true, "message":"...دار الإفتاء 107"}`
**الأخطاء**: `401` توكن غلط · `429` حد اليوم · `400` سؤال ناقص/طويل · `502` فشل الموديل

## الأمان

- التوكن في هيدر `x-app-token`. الوسيط بيرفض أي طلب من غيره.
- حد يومي لكل توكن (`DAILY_LIMIT`، افتراضي 200) عشان نسخة واحدة ما تسحبش الحد كله.
- التوكن ده بيتبعت في الـAPK، فاللي عايزه هيقدر ياخده — الحد اليومي هو الحماية العملية.
  لو التطبيق اتوزّع على ناس كتير: توكن لكل مستخدم، مش توكن واحد للكل.
- مفيش أي مفتاح موديل في الكود ولا في الـAPK. الـsecret الوحيد: `APP_TOKEN`.

## اختبار محلي بدون مفتاح ولا نشر

```bash
node worker/test_local.mjs
```
بيشغّل نفس الـhandler على `env.AI` مزيّف: 15 اختبار (التوكن، الحد اليومي، فلتر الحكم
الشخصي، فحص الإسناد جملة-بجملة، رفض الموديل، فشل الموديل، JSON داخل ```، سؤال طويل).
