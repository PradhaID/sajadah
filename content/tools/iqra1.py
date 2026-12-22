"""Write the Iqra 1 reading drills into content/lessons.json, the same way every run.

The drills are the project's own: each hijaiyah letter read with fathah, alone, then two and three letters joined.
They are letters with harakat, never Quran text. Letters are numbered as in content/hijaiyah.json, from 1.
Alif (1) and hamzah (28) only appear alone: after another letter they would read as a long vowel or change shape.
No item may spell a word of the Quran (compared by its letters, from the built core pack), and every item must shape in
the Madina font with no missing glyph.
Usage, after go run ./cmd/build-content: venv/bin/python content/tools/iqra1.py (needs uharfbuzz and fonttools)
"""
import gzip, io, json, pathlib, random
import uharfbuzz as hb
from fontTools.ttLib import TTFont

ROOT = pathlib.Path(__file__).resolve().parents[1]
letters = json.loads((ROOT / "hijaiyah.json").read_text(encoding="utf-8"))
assert len(letters) == 29
joinable = [n for n in range(1, 30) if n not in (1, 28)]
# Dal, dzal, ra, zai and wau never join the letter after them, so they cannot show "apart, then joined".
joiners = [n for n in joinable if n not in (8, 9, 10, 11, 26)]
chars = {l["char"] for l in letters}

build = ROOT.parent / "build" / "content"
manifest = json.loads((build / "manifest.json").read_text(encoding="utf-8"))
core = next(p for p in manifest["packs"] if p["name"] == "core")
ayat = json.load(gzip.open(build / core["file"]))["ayat"]
quran_words = {"".join(c for c in w if c in chars) for a in ayat for w in a.split()}
rng = random.Random(1)  # a fixed seed: the same drills every time

def rows(items, per=4):
    return [items[i:i + per] for i in range(0, len(items), per)]

def singles(new, before):
    """The new letters alone, then mixed with every letter learnt so far."""
    review = [[n] for n in new + before]
    rng.shuffle(review)
    return [{"kind": "new", "rows": rows([[n] for n in new])}, {"kind": "read", "rows": rows(review[:16])}]

def word(item):
    return "".join(letters[n - 1]["char"] for n in item)

def joined(make, count=24):
    items = []
    for _ in range(20000):  # some sets have fewer items than count once Quran words are left out
        if len(items) == count:
            break
        w = make()
        if w not in items and word(w) not in quran_words:
            items.append(w)
    return [{"kind": "read", "rows": rows(items, 3)}]

drills = {
    "alif-dzal": singles(list(range(1, 10)), []),
    "ra-ain": singles(list(range(10, 19)), list(range(1, 10))),
    "ghain-ya": singles(list(range(19, 30)), list(range(1, 19))),
    "same-letter-pairs": joined(lambda: [n := rng.choice(joinable), n]),
    "different-letter-pairs": joined(lambda: rng.sample(joinable, 2)),
    "combining-letters": [{"kind": "apart", "rows": joined(lambda: [rng.choice(joiners), rng.choice(joinable)], 12)[0]["rows"]}],
    "three-letter-combinations": joined(lambda: rng.sample(joinable, 3)),
}

f = TTFont(ROOT / "sources" / "fonts" / "madina.woff2")
f.flavor = None
data = io.BytesIO()
f.save(data)
font = hb.Font(hb.Face(data.getvalue()))
for blocks in drills.values():
    for d in blocks:
        for row in d["rows"]:
            for item in row:
                buf = hb.Buffer()
                buf.add_str("".join(letters[n - 1]["char"] + "\u064e" for n in item))
                buf.guess_segment_properties()
                hb.shape(font, buf)
                if any(g.codepoint == 0 for g in buf.glyph_infos):
                    raise SystemExit(f"missing glyph in drill item {item}")

path = ROOT / "lessons.json"
levels = json.loads(path.read_text(encoding="utf-8"))
for level in levels:
    if level["slug"] == "iqra-1":
        for lesson in level["lessons"]:
            lesson["drills"] = drills[lesson["slug"]]
path.write_text(json.dumps(levels, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
print("iqra 1 drills written")
