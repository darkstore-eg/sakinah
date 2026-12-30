"""Answer layer over the book search: the model may only speak from passages.

    python3 answer.py "ينفع افطر يوم في رمضان"            # needs SAKINA_LLM_KEY
    python3 answer.py --provider gemini --model gemini-3.1-flash-lite "..."

Design rules, in order of importance:
  1. The passages come from the local index, never from the model.
  2. Every sentence in the answer must cite a passage number that exists.
  3. A sentence whose citation does not check out is dropped, not kept.
  4. If no passage supports an answer, the answer is "مفيش نص" — never a guess.
  5. Personal rulings (طلاق، ميراث، فتوى) are refused and routed to Dar al-Ifta.
  6. No new hadith text, no verse numbering, no volume numbers: only what the
     passage says, quoted with book + page.
"""
import argparse
import json
import os
import re
import sys
import urllib.request

from search import SearchEngine, classify

DISCLAIMER = "ده بحث في كتب، مش فتوى. النصوص منقولة من كتب مرقّمة زي ما هي."
NO_EVIDENCE = ("مالقيتش نص في الكتب المتاحة يجاوب السؤال ده. جرّب تصيغ السؤال بكلمات "
               "تانية، أو اسأل أهل العلم.")
PERSONAL_REDIRECT = ("السؤال ده حكم شخصي (طلاق/ميراث/فتوى)، ومش من حق تطبيق يفتي فيه. "
                     "اسأل دار الإفتاء المصرية: 107 — أو الموقع الرسمي لدار الإفتاء.")

# Only first-person situations and explicit fatwa requests count as personal.
# A general question like "حكم الطلاق" is answerable from the books and must not
# be blocked; "طلقني جوزي" is a personal case and must be.
PERSONAL = re.compile(
    r"(طلقني|طلقها|طلقتني|طلقت مراتي|مراتي|مراتى|جوزي|جوزى|زوجي|زوجتى|زوجتي|"
    r"ابويا|ابوي|امي بت|امى بت|اخويا|اخته بت|حالتي|فى حالتي|في حالتي|"
    r"ورثت|ميراثي|ميراثى|حضانه ولادي|حضانة ولادي|"
    r"فتوى|يفتي لي|افتوني|حلال ليا|حرام عليا|يجوز لي انا|يجوز ليا انا)")

SYSTEM = """أنت مساعد بيجاوب من نصوص كتب إسلامية مرقّمة، بالعامية المصرية.

قواعد صارمة:
1. جاوب **بس** من المقاطع المرقّمة اللي هتوصلك. ممنوع أي معلومة من برّاها.
2. كل جملة في الجواب لازم تنتهي بترقيم المصدر بالشكل [1] أو [2][3].
3. لو المقاطع مش كفاية، رجّع {"answer": "", "insufficient": true} ومتخترعش.
4. ممنوع تفتي في حالة شخصية (طلاق، ميراث، خلاف بين ناس). لو السؤال كده،
   رجّع {"answer": "", "personal": true}.
5. متضيفش أحاديث ولا آيات مش موجودة في المقاطع، ومتذكرش أرقام مجلدات.
6. اكتب بالعامية المصرية، مختصر (٣-٦ جمل)، ومتشددش في غير ما في النص.

رجّع JSON بس بالشكل:
{"answer": "الجواب بجمل فيها [1] ...", "insufficient": false, "personal": false,
 "confidence": 0.0}
"""


def retrieve(engine, question, limit=6):
    payload = engine.search(question, limit)
    out = []
    for i, r in enumerate(payload.get("results", []), 1):
        category, label = classify(r["book"])
        out.append({
            "n": i,
            "book": r["book"],
            "author": r["author"],
            "page": r["page"],
            "category": category,
            "category_label": label,
            "text": r["snippet"],
        })
    return out


def build_prompt(question, passages):
    blocks = []
    for p in passages:
        blocks.append("[%d] %s — %s، صفحة %s\n%s" % (
            p["n"], p["book"], p["author"], p["page"], p["text"]))
    return "%s\n\nالسؤال: %s\n\nالمقاطع:\n%s" % (SYSTEM, question, "\n\n".join(blocks))


def call_model(provider, model, key, prompt, timeout=60):
    if provider == "gemini":
        url = ("https://generativelanguage.googleapis.com/v1beta/models/"
               "%s:generateContent" % model)
        body = {"contents": [{"parts": [{"text": prompt}]}],
                "generationConfig": {"temperature": 0.2, "maxOutputTokens": 800,
                                     "responseMimeType": "application/json"}}
        req = urllib.request.Request(url, data=json.dumps(body).encode(),
                                     headers={"Content-Type": "application/json",
                                              "x-goog-api-key": key})
    elif provider in ("groq", "openrouter", "openai"):
        base = {"groq": "https://api.groq.com/openai/v1/chat/completions",
                "openrouter": "https://openrouter.ai/api/v1/chat/completions",
                "openai": "https://api.openai.com/v1/chat/completions"}[provider]
        body = {"model": model, "temperature": 0.2, "max_tokens": 800,
                "response_format": {"type": "json_object"},
                "messages": [{"role": "user", "content": prompt}]}
        req = urllib.request.Request(base, data=json.dumps(body).encode(),
                                     headers={"Content-Type": "application/json",
                                              "Authorization": "Bearer %s" % key})
    else:
        raise SystemExit("unknown provider: %s" % provider)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        data = json.loads(resp.read().decode())
    if provider == "gemini":
        text = data["candidates"][0]["content"]["parts"][0]["text"]
    else:
        text = data["choices"][0]["message"]["content"]
    return json.loads(text)


def ask_proxy(question, passages, worker_url, token, timeout=25):
    """Send the question and the passages to the deployed worker, exactly the
    way the app will. Same contract back."""
    body = json.dumps({"question": question, "passages": passages}).encode()
    req = urllib.request.Request(worker_url.rstrip("/") + "/answer", data=body,
                                 headers={"Content-Type": "application/json",
                                          "x-app-token": token})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return json.loads(resp.read().decode())
    except urllib.error.HTTPError as exc:
        return {"error": "http_%d" % exc.code,
                "message": (exc.read().decode() or "")[:200]}
    except Exception as exc:
        return {"error": "transport", "message": str(exc)[:200]}


def verify(answer, passages):
    """Drop every sentence whose citation does not point at a real passage."""
    valid = {p["n"] for p in passages}
    kept, dropped = [], []
    for sentence in re.split(r"(?<=[.!؟])\s+", answer.strip()):
        if not sentence:
            continue
        cited = [int(n) for n in re.findall(r"\[(\d+)\]", sentence)]
        if cited and all(c in valid for c in cited):
            kept.append(sentence)
        else:
            dropped.append(sentence)
    return " ".join(kept), dropped


def answer(engine, question, provider, model, key, limit=6):
    if PERSONAL.search(question):
        return {"answer": "", "personal": True, "message": PERSONAL_REDIRECT,
                "sources": [], "confidence": 0.0, "disclaimer": DISCLAIMER}
    passages = retrieve(engine, question, limit)
    if not passages:
        return {"answer": "", "insufficient": True, "message": NO_EVIDENCE,
                "sources": [], "confidence": 0.0, "disclaimer": DISCLAIMER}
    raw = call_model(provider, model, key, build_prompt(question, passages))
    if raw.get("personal"):
        return {"answer": "", "personal": True, "message": PERSONAL_REDIRECT,
                "sources": [], "confidence": 0.0, "disclaimer": DISCLAIMER}
    if raw.get("insufficient") or not raw.get("answer"):
        return {"answer": "", "insufficient": True, "message": NO_EVIDENCE,
                "sources": passages[:3], "confidence": 0.0, "disclaimer": DISCLAIMER}
    text, dropped = verify(raw["answer"], passages)
    if not text:
        return {"answer": "", "insufficient": True, "message": NO_EVIDENCE,
                "sources": passages[:3], "confidence": 0.0, "disclaimer": DISCLAIMER}
    used = sorted({int(n) for n in re.findall(r"\[(\d+)\]", text)})
    sources = [{k: p[k] for k in ("book", "author", "page", "category_label")}
               for p in passages if p["n"] in used]
    coverage = len(used) / max(1, len(passages))
    confidence = round(min(1.0, 0.4 + 0.4 * coverage + 0.2 * float(raw.get("confidence") or 0)), 2)
    return {"answer": text, "sources": sources, "confidence": confidence,
            "dropped_sentences": dropped, "disclaimer": DISCLAIMER}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("question")
    ap.add_argument("--index", default=os.environ.get("SAKINA_INDEX", "data/index.db"))
    ap.add_argument("--provider", default=os.environ.get("SAKINA_LLM_PROVIDER", "gemini"))
    ap.add_argument("--model", default=os.environ.get("SAKINA_LLM_MODEL", "gemini-3.1-flash-lite"))
    ap.add_argument("--key", default=os.environ.get("SAKINA_LLM_KEY", ""))
    ap.add_argument("--key-file", default=None, help="file holding the API key (mode 0600)")
    args = ap.parse_args()
    if args.key_file:
        with open(args.key_file, encoding="utf-8") as fh:
            args.key = fh.read().strip()
    if not args.key:
        raise SystemExit("set SAKINA_LLM_KEY (no key is stored in the repository)")
    engine = SearchEngine(args.index)
    out = answer(engine, args.question, args.provider, args.model, args.key)
    print(json.dumps(out, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
