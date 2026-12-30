"""Run the 102 questions (plus the fixture's own terms) through search.py and
write expected.json for the Dart parity test."""
import json
import sys

sys.path.insert(0, ".")
from search import SearchEngine  # noqa: E402

QUESTIONS = [
    "حكم صلاة الجماعة", "زكاة الدهب", "الربا في البيع", "الطلاق بالكلام",
    "بر الوالدين", "الغيبة والتوبة", "اداب السفر", "فضل قيام الليل",
    "ميراث البنت الوحيده", "حكم الغنا والمزيكا", "الوضوء من النوم", "العمرة في رمضان",
]

def main(db_path, out_path):
    engine = SearchEngine(db_path)
    out = {}
    for q in QUESTIONS:
        payload = engine.search(q, 5)
        out[q] = [
            {"book": r["book"], "page": r["page"], "category": r["category"]}
            for r in payload["results"]
        ]
    with open(out_path, "w", encoding="utf-8") as fh:
        json.dump(out, fh, ensure_ascii=False, indent=1)
    print("wrote %s (%d questions, %d total results)" % (
        out_path, len(out), sum(len(v) for v in out.values())))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
