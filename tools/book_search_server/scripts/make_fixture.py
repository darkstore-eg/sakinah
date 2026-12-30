"""Build a tiny, deterministic Arabic corpus for the Dart/Python parity test.

Synthetic text on purpose: it exercises the normaliser (tashkeel, alef/ya/ha
folding, the dialect map, stopwords) and the ranking, without shipping any
licensed book text inside the repository.
"""
import os
import random

WORDS = ("الصلاة الصلاه الزكاة الزكاه الدهب ذهب الربا البيع الطلاق النكاح الوضوء "
         "الغسل التيمم ميه ماء الصيام صايم الفطر السحور الحج العمرة الميراث البنت "
         "الابن الوقف الهبة الجهاد العلم الادب الكذب الغيبة النميمة الصدق الامانة "
         "بر الوالدين صلة الرحم الجار الضيف السفر المرض الشفاء الدعاء الذكر القران "
         "التفسير الحديث السنة الفقه العقيدة السيرة اللغة النحو البلاغة").split()
MARKS = ("", "\u064e", "\u064f", "\u0650", "\u0652", "\u064b", "\u064c")
# Titles are real so the book-level category rules get exercised too; the text
# itself is synthetic, so no licensed book text lives in the repository.
BOOKS = [
    ("تفسير القرآن العظيم", "ابن كثير", "ms001", ["القران", "التفسير", "الايه", "السوره"]),
    ("المغني لابن قدامة", "ابن قدامة", "ms002", ["البيع", "الربا", "الطلاق", "الوقف", "الميراث"]),
    ("الأذكار", "النووي", "ms003", ["الذكر", "الدعاء", "الادب", "الصدق", "الغيبة"]),
]


def _variants(words):
    out = []
    for w in words:
        out.append(w)
        if w.startswith("ال"):
            out.append(w[2:])      # bare form, so both "زكاة" and "الزكاة" hit
    return out


def passage(rng, bias):
    pool = _variants(WORDS) + _variants(bias) * 4
    return " ".join(rng.choice(pool) + rng.choice(MARKS) for _ in range(rng.randint(60, 120)))


def main(out_dir="fixture_corpus", seed=7):
    rng = random.Random(seed)
    os.makedirs(out_dir, exist_ok=True)
    for title, author, src, bias in BOOKS:
        lines = ["#META# 020.BookTITLE :: %s" % title,
                 "#META# 010.AuthorNAME :: %s" % author,
                 "#META# 011.AuthorDIED :: 900",
                 "#META#Header#End#"]
        for page in range(1, 9):
            lines.append("ms%03d" % page)
            for _ in range(10):
                lines.append(passage(rng, bias))
        name = "%s.%s.Shamela00%s-ara1" % ("0001", title.replace(" ", ""), src[-3:])
        with open(os.path.join(out_dir, name), "w", encoding="utf-8") as fh:
            fh.write("\n".join(lines) + "\n")
    print("wrote %d books into %s" % (len(BOOKS), out_dir))


if __name__ == "__main__":
    import sys
    main(sys.argv[1] if len(sys.argv) > 1 else "fixture_corpus")
