"""Evaluate retrieval on 20 dev + 82 held-out questions. Usage: python3 eval100.py DB"""
import json, sqlite3, sys, time, statistics as st
from search import normalize, query_terms, is_displayable

db = sys.argv[1]
c = sqlite3.connect(db)
N = c.execute("select count(*) from p").fetchone()[0]
DF = {t: d for t, d in c.execute("select term, doc from df")}
CUT = 0.10

DEV = [("صلاة القاعد","ينفع اصلي وانا قاعد على الكرسي عشان رجلي مكسورة",["قعود","صلاه"]),
("زكاة الذهب","زكاة الدهب اللي في البيت بتتحسب ازاي",["ذهب","زكاه"]),
("كفارة اليمين","حلفت بالله وكدبت ايه كفارة اليمين",["كفاره","يمين"]),
("الصائم الناسي","اكلت وانا صايم ناسي صيامي صحيح",["ناسي","صوم"]),
("التيمم","مفيش ميه خالص اتيمم ازاي",["تيمم"]),
("قيام الليل","ايه فضل قيام الليل",["قيام الليل"]),
("آداب الأكل","اداب الاكل ايه",["اداب","اكل"]),
("الطلاق","الطلاق بالكلام من غير شهود بيحصل",["طلاق"]),
("الميراث","ميراث البنت الوحيده كام",["ميراث","بنت"]),
("صلاة المسافر","صلاة المسافر بتتقصر ازاي",["مسافر","قصر"]),
("الغيبة","الغيبه والتوبه منها",["غيبه"]),
("بر الوالدين","فضل بر الوالدين",["والدين"]),
("نوم ينقض الوضوء","لو نمت ينقض وضوئي",["نوم","وضوء"]),
("الملاهي","حكم الغنا والمزيكا",["ملاهي"]),
("الربا","الربا في البيع بالتقسيط",["ربا"]),
("صلاة الجمعة","صلاة الجمعه لو فاتتني",["جمعه","صلاه"]),
("الأضحية","الاضحيه عن الميت",["اضحيه"]),
("كفارة رمضان","افطرت في رمضان متعمد اعمل ايه",["رمضان","كفاره"]),
("دعاء المسجد","دعاء دخول المسجد ايه",["دعاء","مسجد"]),
("الجماعة","صلاة الجماعه في المسجد افضل من البيت",["جماعه","مسجد"])]
HOLD = [tuple(x) for x in json.load(open("q80.json"))]

def evaluate(rows, label):
    r1 = r3 = r5 = 0; rr = []; oos = 0; lat = []; short = []
    for name, q, terms in rows:
        toks = query_terms(q)
        keep = [t for t in toks if DF.get(t, 0) <= CUT * N] or toks
        expr = " OR ".join('"%s"' % t for t in keep)
        t0 = time.perf_counter()
        hits = c.execute("select p.norm_placeholder from p where 0").fetchall() if False else None
        raw = c.execute("select p.book, p.author, p.page, p.text from f join p on p.id=f.rowid "
                        "where f match ? order by bm25(f) limit 20", (expr,)).fetchall()
        res = [r for r in raw if is_displayable(r[0], r[1])][:5]
        if len(res) < 3:
            short.append((name, len(res)))
        lat.append((time.perf_counter() - t0) * 1000)
        rank = None
        for i, (b, a, pg, txt) in enumerate(res, 1):
            n = normalize(txt)
            if all(t in n for t in terms):
                rank = i; break
        if rank is None:
            # out of sample if no passage anywhere contains the terms
            cnt = c.execute("select count(*) from p where " + " and ".join("text like ?" for _ in terms),
                            ["%" + t + "%" for t in terms]).fetchone()[0] if False else 1
        rr.append(rank or 99)
        r1 += rank == 1; r3 += bool(rank and rank <= 3); r5 += bool(rank and rank <= 5)
    n = len(rows)
    print("   queries with fewer than 3 displayable results: %d/%d" % (len(short), n))
    print("%-14s n=%d rank1 %.0f%% top3 %.0f%% top5 %.0f%% MRR %.2f | p50 %.0f ms p95 %.0f ms" % (
        label, n, 100*r1/n, 100*r3/n, 100*r5/n, sum(1/r for r in rr)/n,
        st.median(lat), sorted(lat)[int(.95*len(lat))-1]))
    return dict(n=n, r1=r1, r3=r3, r5=r5, mrr=sum(1/r for r in rr)/n,
                p50=st.median(lat), p95=sorted(lat)[int(.95*len(lat))-1])

print("db=%s passages=%d" % (db, N))
a = evaluate(DEV, "dev-20")
b = evaluate(HOLD, "holdout-82")
tot = a["n"] + b["n"]
print("ALL-102: rank1 %.0f%% top3 %.0f%% top5 %.0f%%" % (
    100*(a["r1"]+b["r1"])/tot, 100*(a["r3"]+b["r3"])/tot, 100*(a["r5"]+b["r5"])/tot))
