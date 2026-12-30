// Runs the worker's own fetch handler against a fake Gemini, so the contract,
// the token check, the rate limit and the citation check are all proven without
// a real API key.  node worker/test_local.mjs
import worker from './src/index.js';

let mode = 'ok';
let upstreamCalls = 0;

// The worker now calls env.AI.run (Workers AI binding), so the fake lives there
// instead of in fetch. No key, no network.
const fakeAI = {
  async run(model, opts) {
    upstreamCalls += 1;
    if (mode === 'fail') throw new Error('inference failed');
    if (mode === 'garbage') return { response: 'مش JSON خالص' };
    const payload = {
      ok: {
        answer: 'الصلاة في الجماعة أفضل. والفقهاء ذكروا ذلك [1]. وهذا نص صريح [2].',
        insufficient: false, personal: false, confidence: 0.8,
      },
      fenced: {
        answer: 'جواب مسند [1].', insufficient: false, personal: false, confidence: 0.6,
      },
      badcite: { answer: 'كلام مش مسند [9].', insufficient: false, personal: false, confidence: 0.9 },
      mixed: { answer: 'جملة مسندة [1]. وجملة مخترعة [7].', insufficient: false, personal: false, confidence: 0.5 },
      insufficient: { answer: '', insufficient: true, personal: false, confidence: 0 },
    }[mode];
    const body = mode === 'fenced' ? '```json\n' + JSON.stringify(payload) + '\n```' : JSON.stringify(payload);
    return { response: body };
  },
};

const env = { APP_TOKEN: 'tok', DAILY_LIMIT: '100', AI: fakeAI };
const passages = [
  { n: 1, book: 'المجموع', author: 'النووي', page: '1644', text: 'صلاة الجماعة أفضل من صلاة الفذ', category_label: 'فقه' },
  { n: 2, book: 'زاد المعاد', author: 'ابن القيم', page: '324', text: 'فضل صلاة الجماعة', category_label: 'سيرة' },
];
const call = (path, { method = 'POST', token = 'tok', body } = {}) =>
  worker.fetch(new Request(`https://w.dev${path}`, {
    method,
    headers: token ? { 'x-app-token': token, 'content-type': 'application/json' } : { 'content-type': 'application/json' },
    body: body ? JSON.stringify(body) : undefined,
  }), env);

let pass = 0, fail = 0;
const check = (name, cond, extra = '') => {
  if (cond) { pass += 1; console.log('  ok   ' + name); }
  else { fail += 1; console.log('  FAIL ' + name + ' ' + extra); }
};

const h = await call('/health', { method: 'GET' });
check('health', h.status === 200 && (await h.json()).ok === true);

const noTok = await call('/answer', { token: '', body: { question: 'x', passages } });
check('no token -> 401', noTok.status === 401);
const badTok = await call('/answer', { token: 'nope', body: { question: 'x', passages } });
check('wrong token -> 401', badTok.status === 401);

upstreamCalls = 0;
const personal = await call('/answer', { body: { question: 'طلقني جوزي وعايزة اعرف حقي', passages } });
const personalBody = await personal.json();
check('personal refused without calling the model', personalBody.personal === true && upstreamCalls === 0);

const noPass = await call('/answer', { body: { question: 'حكم صلاة الجماعة', passages: [] } });
check('no passages -> insufficient', (await noPass.json()).insufficient === true);

mode = 'ok';
const ok = await call('/answer', { body: { question: 'حكم صلاة الجماعة', passages } });
const okBody = await ok.json();
check('answer kept, both sources cited', ok.status === 200 && okBody.sources.length === 2 && okBody.confidence > 0.5,
  JSON.stringify(okBody));
check('contract keys present',
  ['answer', 'sources', 'confidence', 'disclaimer'].every((k) => k in okBody) &&
  ['book', 'author', 'page', 'category_label'].every((k) => k in okBody.sources[0]));

mode = 'badcite';
const bad = await call('/answer', { body: { question: 'حكم صلاة الجماعة', passages } });
const badBody = await bad.json();
check('every sentence with a fake citation is dropped -> insufficient', badBody.insufficient === true, JSON.stringify(badBody));

mode = 'mixed';
const mixed = await call('/answer', { body: { question: 'حكم صلاة الجماعة', passages } });
const mixedBody = await mixed.json();
check('mixed answer keeps only the cited sentence',
  mixedBody.answer.includes('[1]') && !mixedBody.answer.includes('[7]') && mixedBody.dropped_sentences.length === 1,
  JSON.stringify(mixedBody));

mode = 'insufficient';
const ins = await call('/answer', { body: { question: 'مين كسب كاس العالم', passages } });
check('model says insufficient -> refusal, no answer text', (await ins.json()).insufficient === true);

mode = 'fenced';
const fenced = await call('/answer', { body: { question: 'حكم صلاة الجماعة', passages } });
check('fenced ```json output is parsed', (await fenced.json()).answer.includes('[1]'));

mode = 'garbage';
const garbage = await call('/answer', { body: { question: 'حكم صلاة الجماعة', passages } });
check('model returns junk -> 502, never a made-up answer', garbage.status === 502);

mode = 'fail';
const failed = await call('/answer', { body: { question: 'حكم صلاة الجماعة', passages } });
check('upstream failure -> 502, not a made-up answer', failed.status === 502);

const limited = { ...env, DAILY_LIMIT: '1' };
const first = await worker.fetch(new Request('https://w.dev/answer', {
  method: 'POST', headers: { 'x-app-token': 'tok', 'content-type': 'application/json' },
  body: JSON.stringify({ question: 'حكم صلاة الجماعة', passages }),
}), limited);
mode = 'ok';
const second = await worker.fetch(new Request('https://w.dev/answer', {
  method: 'POST', headers: { 'x-app-token': 'tok', 'content-type': 'application/json' },
  body: JSON.stringify({ question: 'حكم صلاة الجماعة', passages }),
}), limited);
check('daily limit -> 429 on the second call with cap 1', second.status === 429, 'first=' + first.status);

const long = await call('/answer', { body: { question: 'ا'.repeat(201), passages } });
check('question over 200 chars -> 400', long.status === 400);

console.log(`\n${pass} passed, ${fail} failed`);
process.exit(fail ? 1 : 0);
