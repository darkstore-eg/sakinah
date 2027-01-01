/**
 * SAKINA answer proxy — holds the Gemini key so the app never does.
 *
 * The app searches its own local index, then POSTs the question plus the
 * passages it retrieved. This worker asks the model to answer from those
 * passages only, checks every sentence's citation, and returns the same JSON
 * shape answer.py produces, so the screen needs no changes.
 *
 *   POST /answer
 *   header: x-app-token: <shared token>
 *   body: { "question": "...", "passages": [{n, book, author, page, text, category_label}] }
 *
 *   GET /health -> {"ok":true}
 */

const DISCLAIMER = 'ده بحث في كتب، مش فتوى. النصوص منقولة من كتب مرقّمة زي ما هي.';
const NO_EVIDENCE = 'مالقيتش نص في الكتب المتاحة يجاوب السؤال ده. جرّب تصيغ السؤال بكلمات تانية، أو اسأل أهل العلم.';
const PERSONAL_REDIRECT = 'السؤال ده حكم شخصي (طلاق/ميراث/فتوى)، ومش من حق تطبيق يفتي فيه. اسأل دار الإفتاء المصرية: 107 — أو الموقع الرسمي لدار الإفتاء.';

const PERSONAL = /(طلقني|طلقها|طلقتني|طلقت مراتي|مراتي|مراتى|جوزي|جوزى|زوجي|زوجتى|زوجتي|ابويا|ابوي|امي بت|امى بت|اخويا|اخته بت|حالتي|فى حالتي|في حالتي|ورثت|ميراثي|ميراثى|حضانه ولادي|حضانة ولادي|فتوى|يفتي لي|افتوني|حلال ليا|حرام عليا|يجوز لي انا|يجوز ليا انا)/;

const SYSTEM = `أنت مساعد بيجاوب من نصوص كتب إسلامية مرقّمة، بالعامية المصرية.

قواعد صارمة:
1. جاوب بس من المقاطع المرقّمة اللي هتوصلك. ممنوع أي معلومة من برّاها.
2. كل جملة في الجواب لازم تنتهي بترقيم المصدر بالشكل [1] أو [2][3].
3. الرفض (insufficient) مسموح بس لما مفيش أي مقطع بيتكلم عن موضوع السؤال خالص. لو مقطع فيه نص عن الموضوع — ولو كان عنوان باب وتحته الحديث أو الحكم — ده دليل كافي، وجاوب منه.
3ب. علامات إن المقطع فيه حكم أو فضل: يجب، يحرم، يستحب، يكره، سنة، فرض، واجب، جائز، لا يجوز، كفارة، فضل، أجر، ثواب، صاع، نصاب. لو واحدة منها في مقطع بيرد على السؤال، جاوب منه واذكر رقمه.
3ج. السؤال بالعامية والمقطع بالفصحى: لو المعنى واحد متطلبش تطابق الألفاظ، ومترفضش بسبب اختلاف الصياغة.
4. ممنوع تفتي في حالة شخصية (طلاق، ميراث، خلاف بين ناس). لو السؤال كده، رجّع {"answer": "", "personal": true}.
5. متضيفش أحاديث ولا آيات مش موجودة في المقاطع، ومتذكرش أرقام مجلدات.
6. اكتب بالعامية المصرية، مختصر (٣-٦ جمل).

رجّع JSON بس بالشكل:
{"answer": "الجواب بجمل فيها [1] ...", "insufficient": false, "personal": false, "confidence": 0.0}`;

const json = (body, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' },
  });

/** OpenITI text is marked up: ~~ joins lines, # marks a new section, § a chapter.
 *  Left raw, the model reads a passage as a pile of fragments and refuses. */
function cleanPassage(text) {
  return String(text || '')
    .replace(/~~/g, ' ')
    .replace(/\s*#\s*/g, '. ')
    .replace(/§/g, ' ')
    .replace(/PageV\d+P\d+/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

const TASHKEEL = /[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]/g;
const RULING = /(يجب|يحرم|يستحب|يكره|سنه|فرض|واجب|جائز|لا يجوز|كفاره|فضل|اجر|ثواب|صاع|نصاب|حكم)/;

/** Words of the question that should show up in a passage that answers it. */
function queryTerms(question) {
  const norm = String(question)
    .replace(TASHKEEL, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/[^\u0621-\u064A\s]/g, ' ');
  return norm
    .split(/\s+/)
    .map((w) => (w.length > 3 && w.startsWith('ال') ? w.slice(2) : w))
    .filter((w) => w.length > 2);
}

function normText(text) {
  return String(text)
    .replace(TASHKEEL, '')
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ى/g, 'ي')
    .replace(/ة/g, 'ه')
    .replace(/[^\u0621-\u064A\s]/g, ' ');
}

/** The passage most likely to hold the ruling, or null. Used only to give a
 *  refused answer a second, narrower look instead of rejecting outright. */
function bestEvidence(question, passages) {
  const terms = queryTerms(question);
  if (!terms.length) return null;
  let best = null;
  let bestScore = 0;
  passages.forEach((p, index) => {
    const words = new Set(normText(cleanPassage(p.text)).split(/\s+/));
    const hits = terms.filter((t) => words.has(t)).length;
    if (hits < 1) return;
    // The search engine already ranked these; its order is better evidence than
    // a raw word count (counting alone picked a passage about "فضل الحمد" over
    // the one about "بر الوالدين"). Earlier passages keep a bonus.
    const rankBonus = (passages.length - index) / passages.length;
    const score = hits + (RULING.test(normText(cleanPassage(p.text))) ? 1 : 0) + 1.5 * rankBonus;
    if (score > bestScore) { bestScore = score; best = p; }
  });
  return best;
}

function buildPrompt(question, passages) {
  const blocks = passages.map(
    (p) => `[${p.n}] ${p.book} — ${p.author}، صفحة ${p.page}\n${cleanPassage(p.text)}`,
  );
  return `السؤال: ${question}\n\nالمقاطع:\n${blocks.join('\n\n')}`;
}

function buildRetryPrompt(question, passage) {
  return `السؤال: ${question}\n\nأقرب مقطع لموضوع السؤال:\n[${passage.n}] ${passage.book} — ${passage.author}، صفحة ${passage.page}\n${cleanPassage(passage.text)}\n\nاقرا المقطع للآخر: فيه نص بيجاوب السؤال (حكم، فضل، عدد، كفارة، نصاب)؟ لو أيوة، جاوب منه بالعامية المصرية، وكل جملة تنتهي بـ[${passage.n}]. لو مفيش نص بيجاوب، رجّع insufficient.`;
}

/** Drop every sentence whose citation does not point at a real passage. */
function verify(answer, passages) {
  const valid = new Set(passages.map((p) => Number(p.n)));
  const kept = [];
  const dropped = [];
  for (const sentence of String(answer).split(/(?<=[.!؟])\s+/)) {
    if (!sentence.trim()) continue;
    const cited = [...sentence.matchAll(/\[(\d+)\]/g)].map((m) => Number(m[1]));
    if (cited.length && cited.every((n) => valid.has(n))) kept.push(sentence.trim());
    else dropped.push(sentence.trim());
  }
  return { text: kept.join(' '), dropped };
}

const DEFAULT_MODEL = '@cf/qwen/qwen3-30b-a3b-fp8';

/** Strip ```json fences some models add around JSON. */
function parseModelJson(text) {
  const cleaned = String(text || '').trim().replace(/^```(?:json)?/i, '').replace(/```$/, '').trim();
  try {
    return JSON.parse(cleaned);
  } catch {
    const start = cleaned.indexOf('{');
    const end = cleaned.lastIndexOf('}');
    if (start >= 0 && end > start) {
      try { return JSON.parse(cleaned.slice(start, end + 1)); } catch { /* fall through */ }
    }
    throw new Error('model did not return JSON');
  }
}

/**
 * Workers AI: no key, no external account, billed against the Cloudflare
 * account's daily Neurons. The binding is `env.AI` (see wrangler.toml).
 */
async function callWorkersAI(env, prompt) {
  const model = env.AI_MODEL || DEFAULT_MODEL;
  const res = await env.AI.run(model, {
    messages: [
      { role: 'system', content: SYSTEM },
      { role: 'user', content: prompt },
    ],
    temperature: 0.2,
    max_tokens: 800,
  });
  const text = res?.response ?? res?.result?.response ?? res?.choices?.[0]?.message?.content ?? '';
  return parseModelJson(text);
}

/** Optional fallback, off unless GEMINI_API_KEY is set. */
async function callGemini(env, prompt) {
  const model = env.GEMINI_MODEL || 'gemini-3.5-flash-lite';
  const res = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
    {
      method: 'POST',
      headers: { 'content-type': 'application/json', 'x-goog-api-key': env.GEMINI_API_KEY },
      body: JSON.stringify({
        contents: [{ parts: [{ text: prompt }] }],
        generationConfig: { temperature: 0.2, maxOutputTokens: 800, responseMimeType: 'application/json' },
      }),
    },
  );
  if (!res.ok) throw new Error(`gemini ${res.status}`);
  const data = await res.json();
  return parseModelJson(data?.candidates?.[0]?.content?.parts?.[0]?.text ?? '');
}

async function callModel(env, prompt) {
  try {
    return await callWorkersAI(env, prompt);
  } catch (err) {
    if (env.GEMINI_API_KEY) return callGemini(env, prompt);
    throw err;
  }
}

/** Per-token daily counter: KV when bound, in-memory for local runs. */
const memory = new Map();
async function overLimit(env, token) {
  const cap = Number(env.DAILY_LIMIT || 200);
  const key = `rl:${token}:${new Date().toISOString().slice(0, 10)}`;
  if (env.RATE_KV) {
    const used = Number((await env.RATE_KV.get(key)) || 0);
    if (used >= cap) return true;
    await env.RATE_KV.put(key, String(used + 1), { expirationTtl: 172800 });
    return false;
  }
  const used = (memory.get(key) || 0) + 1;
  memory.set(key, used);
  return used > cap;
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === '/health') return json({ ok: true });

    if (url.pathname !== '/answer') return json({ error: 'not found' }, 404);
    if (request.method !== 'POST') return json({ error: 'method not allowed' }, 405);

    const token = request.headers.get('x-app-token') || '';
    if (!env.APP_TOKEN || token !== env.APP_TOKEN) return json({ error: 'unauthorized' }, 401);
    if (await overLimit(env, token)) {
      return json({ error: 'rate_limited', message: 'وصلت حد الأسئلة النهاردة، جرّب بكرة' }, 429);
    }

    let body;
    try {
      body = await request.json();
    } catch {
      return json({ error: 'invalid json' }, 400);
    }
    const question = String(body.question || '').trim();
    const passages = Array.isArray(body.passages) ? body.passages.slice(0, 8) : [];
    if (!question) return json({ error: 'missing question' }, 400);
    if (question.length > 200) return json({ error: 'question longer than 200 characters' }, 400);

    if (PERSONAL.test(question)) {
      return json({ answer: '', personal: true, message: PERSONAL_REDIRECT, sources: [], confidence: 0, disclaimer: DISCLAIMER });
    }
    if (!passages.length) {
      return json({ answer: '', insufficient: true, message: NO_EVIDENCE, sources: [], confidence: 0, disclaimer: DISCLAIMER });
    }

    let raw;
    try {
      raw = await callModel(env, buildPrompt(question, passages));
    } catch (err) {
      return json({ error: 'upstream_failed', message: 'الخدمة مش متاحة دلوقتي، جرّب تاني' }, 502);
    }

    if (raw.personal) {
      return json({ answer: '', personal: true, message: PERSONAL_REDIRECT, sources: [], confidence: 0, disclaimer: DISCLAIMER });
    }
    if (raw.insufficient || !raw.answer) {
      // One narrower look before rejecting: the model refuses passages that do
      // carry the ruling (a chapter heading followed by the hadith, or a ruling
      // stated in classical wording the question does not reuse). Only the
      // refused cases pay for this second call.
      const evidence = bestEvidence(question, passages);
      if (evidence) {
        try {
          const second = await callModel(env, buildRetryPrompt(question, evidence));
          if (second && !second.insufficient && second.answer) {
            const kept = verify(second.answer, passages);
            if (kept.text) {
              const used2 = [...new Set([...kept.text.matchAll(/\[(\d+)\]/g)].map((m) => Number(m[1])))].sort((a, b) => a - b);
              return json({
                answer: kept.text,
                sources: passages.filter((p) => used2.includes(Number(p.n)))
                  .map((p) => ({ book: p.book, author: p.author, page: p.page, category_label: p.category_label ?? null })),
                confidence: Math.round(Math.min(1, 0.4 + 0.4 * (used2.length / Math.max(1, passages.length)) + 0.2 * Number(second.confidence || 0)) * 100) / 100,
                dropped_sentences: kept.dropped,
                retried: true,
                disclaimer: DISCLAIMER,
              });
            }
          }
        } catch { /* fall through to the honest refusal */ }
      }
      return json({ answer: '', insufficient: true, message: NO_EVIDENCE, sources: passages.slice(0, 3), confidence: 0, disclaimer: DISCLAIMER });
    }

    const { text, dropped } = verify(raw.answer, passages);
    if (!text) {
      return json({ answer: '', insufficient: true, message: NO_EVIDENCE, sources: passages.slice(0, 3), confidence: 0, disclaimer: DISCLAIMER });
    }
    const used = [...new Set([...text.matchAll(/\[(\d+)\]/g)].map((m) => Number(m[1])))].sort((a, b) => a - b);
    const sources = passages
      .filter((p) => used.includes(Number(p.n)))
      .map((p) => ({ book: p.book, author: p.author, page: p.page, category_label: p.category_label ?? null }));
    const coverage = used.length / Math.max(1, passages.length);
    const confidence = Math.min(1, 0.4 + 0.4 * coverage + 0.2 * Number(raw.confidence || 0));
    return json({
      answer: text,
      sources,
      confidence: Math.round(confidence * 100) / 100,
      dropped_sentences: dropped,
      disclaimer: DISCLAIMER,
    });
  },
};
