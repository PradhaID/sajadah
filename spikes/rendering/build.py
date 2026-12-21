"""Build pages.js for the rendering spike.

Usage: python3 build.py DATA_DIR
DATA_DIR holds uth.txt, uth2017.txt, taj.json, meta.xml (sources: docs/RESEARCH.md).
"""
import bisect, difflib, json, pathlib, re, sys

PAGES = [1, 2, 19, 50, 187, 226, 236, 293, 440, 604]
data = pathlib.Path(sys.argv[1])


def ayat(name):
    out = {}
    for line in (data / name).read_text(encoding="utf-8-sig").splitlines():
        p = line.split("|")
        if len(p) == 3:
            out[int(p[0]), int(p[1])] = p[2]
    assert len(out) == 6236
    return out


old, new = ayat("uth2017.txt"), ayat("uth.txt")
starts = [(int(s), int(a)) for s, a in
          re.findall(r'<page index="\d+" sura="(\d+)" aya="(\d+)"', (data / "meta.xml").read_text())]
assert len(starts) == 604
pages = {p: [] for p in PAGES}
lost = 0
for item in json.loads((data / "taj.json").read_text()):
    key = item["surah"], item["ayah"]
    page = bisect.bisect_right(starts, key)
    if page not in pages:
        continue
    src, dst = old[key], new[key]
    assert max(map(ord, dst)) < 0x10000  # code point offsets equal JavaScript offsets
    pos = {}
    for m in difflib.SequenceMatcher(None, src, dst, autojunk=False).get_matching_blocks():
        pos.update((m.a + i, m.b + i) for i in range(m.size))
    marks = []
    for n in item["annotations"]:
        hit = [pos[i] for i in range(n["start"], n["end"]) if i in pos]
        if hit:
            marks.append([n["rule"], min(hit), max(hit) + 1])
        else:
            lost += 1
    pages[page].append({"s": key[0], "a": key[1], "t": dst, "m": sorted(marks, key=lambda m: m[1])})

notice = """/* Tanzil Quran Text (Uthmani, Version 1.1). Copyright (C) 2007-2026 Tanzil Project.
License: Creative Commons Attribution 3.0. Verbatim copies only; changing the text is not allowed.
Source and updates: https://tanzil.net
Tajweed: cpfair/quran-tajweed, CC BY 4.0, offsets remapped. NOT REVIEWED BY A SCHOLAR. */
"""
(pathlib.Path(__file__).parent / "pages.js").write_text(
    notice + "window.PAGES=" + json.dumps(pages, ensure_ascii=False) + ";\n", encoding="utf-8")
print("pages", len(pages), "ayat", sum(map(len, pages.values())),
      "marks", sum(len(a["m"]) for p in pages.values() for a in p), "unmatched", lost)
