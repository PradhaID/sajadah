"""Draw all 604 printed pages as placed glyphs, in both weights.

Usage: python3 content/tools/draw_pages.py [CORE_JSON] [OUT_DIR]   (defaults: build/core.json, build/drawings)

Writes light.json and bold.json. A line is a surah number (heading) or [letter scale, left edge, words]; a word is
[glyph, x, y, rule, glyph, x, y, rule, ...] in font units. x is the distance
from the glyph before it on the line (the first: from the left edge). Rule 0 means none, n the rule n-1 of the core pack.
Words are in reading order: the words of the ayat from the line's start in the core pack, and one for each ayah number.
The build stops if a glyph is missing, a letter would change or a tajweed mark would be invisible.
"""
import hashlib, json, multiprocessing, pathlib, sys
import mushaf

core_file = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else mushaf.ROOT / "build/core.json"
out = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else mushaf.ROOT / "build/drawings"
raw = core_file.read_bytes(); core = json.loads(raw)
where = [(s["n"], a + 1) for s in core["surahs"] for a in range(s["ayat"])]

ayat = []  # per ayah: its words without the basmala, as (text, {position: (rule number + 1, mark)})
for i, text in enumerate(core["ayat"]):
    owner = {n: (r + 1, (i, k)) for k, (r, s, e) in enumerate(core["tajweed"][i]) for n in range(s, e)}
    words, at = [], 0
    for w in mushaf.WORDS.split(text):
        words.append((w.rstrip(), {n: owner[at + n] for n in range(len(w)) if at + n in owner})); at += len(w)
    s, a = where[i]
    ayat.append(words[4:] if a == 1 and core["basmala"][s - 1] else words)
index = {k: i for i, k in enumerate(where)}
starts = [tuple(l) for p in core["lines"] for l in p if isinstance(l, list)]
following = dict(zip(starts, starts[1:] + [(115, 1, 0)]))


def line_words(line):
    if isinstance(line, str): return [(w, {}) for w, _ in ayat[0]]
    got, (s, a, w), stop = [], line, following[tuple(line)]
    i = index[s, a]
    while i < len(where) and (*where[i], w) < stop:
        if w < len(ayat[i]): got.append(ayat[i][w]); w += 1
        else: got.append((mushaf.number(where[i][1]), {})); i += 1; w = 0
    return got


def draw(job):
    name, pages = job; face = mushaf.Face(name); done, shown, used = {}, set(), set()
    for page in pages:
        lines = []
        for line in core["lines"][page - 1]:
            if isinstance(line, str) and line[0] == "S": lines.append(int(line[1:])); continue
            words = line_words(line); nxt = following[tuple(line)] if isinstance(line, list) else None
            wide, left, items = mushaf.place(face, page, line, nxt, words)
            drawn = [[] for _ in words]
            for g, x, y, mark, w in items:
                drawn[w] += [g, x, y, mark[0] if mark else 0]; used.add(g)
                if mark: shown.add(mark)
            before = 0
            for word in drawn:
                for n in range(1, len(word), 4): word[n], before = word[n] - before, word[n]
            assert all(drawn), f"page {page}: a word has no ink"
            lines.append([wide, left, drawn])
        done[page] = lines
    return name, done, shown, {g: face.outline(g) for g in used}


if __name__ == "__main__":
    every = range(1, len(core["pages"]) + 1); parts = max(2, min(6, multiprocessing.cpu_count() - 2))
    jobs = [(name, every[n::parts]) for name in mushaf.FONTS for n in range(parts)]
    with multiprocessing.get_context("spawn").Pool(parts) as pool: results = pool.map(draw, jobs, chunksize=1)
    out.mkdir(parents=True, exist_ok=True)
    marks = {(r + 1, (i, k)) for i, ms in enumerate(core["tajweed"]) for k, (r, _, _) in enumerate(ms)}
    for name, weight in (("new", "light"), ("old", "bold")):
        pages, outlines, shown = {}, {}, set()
        for n, done, seen, shapes in results:
            if n == name: pages |= done; shown |= seen; outlines |= shapes
        hidden = marks - shown
        if hidden: raise SystemExit(f"{weight}: {len(hidden)} tajweed marks would be invisible, e.g. {[(where[i], core['rules'][r - 1]) for r, (i, _) in sorted(hidden)[:8]]}")
        text = json.dumps({"format": 1, "weight": weight, "core_sha256": hashlib.sha256(raw).hexdigest(), "width": mushaf.TARGET[name],
                           "outlines": {str(g): outlines[g] for g in sorted(outlines)}, "pages": [pages[p] for p in every]}, separators=(",", ":"))
        (out / f"{weight}.json").write_text(text + "\n")
        glyphs = sum(len(w) // 4 for p in pages.values() for l in p if isinstance(l, list) for w in l[2])
        print(f"{weight}: {len(pages)} pages, {glyphs} glyphs, {len(outlines)} shapes, all {len(marks)} tajweed marks visible, {len(text) // 1024} KB")
