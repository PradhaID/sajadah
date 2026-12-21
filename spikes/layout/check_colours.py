"""Check in the whole Quran that every tajweed mark gets a colour and that no colour spills to another letter.

Lists glyphs that were shaped together with characters of another colour, and the colour each one gets.

Usage: python3 check_colours.py DATA_DIR OUT_DIR new|old   (tajweed: cpfair/quran-tajweed, remapped as in build.py, not reviewed)
"""
import bisect, difflib, json, sys
from collections import Counter, defaultdict
which = sys.argv.pop(3)
import draw_pages as dp

face, name = dp.Face(which), dp.APP_NAME[which]
def ayat(file): return {(int(p[0]), int(p[1])): p[2] for p in (l.split("|") for l in (dp.data / file).read_text(encoding="utf-8-sig").splitlines()) if len(p) == 3}
old, new = ayat("uth2017.txt"), ayat("uth.txt")
glyphs = marks = lost = 0; kinds, where, hidden = Counter(), defaultdict(list), []
for item in json.loads((dp.data / "taj.json").read_text()):
    key = item["surah"], item["ayah"]; src, dst = old[key], new[key]; pos = {}
    if src == dst: pos = {i: i for i in range(len(src))}
    else:
        for m in difflib.SequenceMatcher(None, src, dst, autojunk=False).get_matching_blocks(): pos.update((m.a + i, m.b + i) for i in range(m.size))
    owner = {}
    for n, a in enumerate(sorted(item["annotations"], key=lambda a: a["start"])):
        hit = [pos[i] for i in range(a["start"], a["end"]) if i in pos]
        if not hit: lost += 1; continue
        marks += 1
        for i in range(min(hit), max(hit) + 1): owner[i] = (n, a["rule"])
    words, at = [], 0
    for w in dp.WORDS.split(dst): words.append((w.rstrip(), {i: owner[at + i] for i in range(len(w)) if at + i in owner})); at += len(w)
    text, who = face.text(words); infos = [g for g in face.run(text).glyph_infos if text[g.cluster] != " "]
    cl = sorted({g.cluster for g in infos}); shown = set()
    for g in infos:
        nxt = bisect.bisect_right(cl, g.cluster); end = cl[nxt] if nxt < len(cl) else len(text)
        chars = [i for i in range(g.cluster, end) if text[i] != " "]; found = [who[i] or None for i in chars]; glyphs += 1
        if not face.outline(g.codepoint): continue
        first = face.colour_of(g.codepoint, text, who, g.cluster, end) or None
        if first: shown.add(first)
        colours = [dp.lib["colour"](f[1]) if f else 0 for f in found]
        if len(set(colours)) > 1:
            kind = (face.tt.getGlyphName(g.codepoint).split(".")[0], " + ".join(f"U+{ord(text[i]):04X}:{f[1] if f else 'plain'}" for i, f in zip(chars, found)) + f"  -> {first[1] if first else 'plain'}")
            kinds[kind] += 1; where[kind].append("%d:%d" % key)
    hidden += [(*key, r) for n, r in set(owner.values()) - shown]
print(f"{name}: {marks} tajweed marks ({lost} not matched), {glyphs} glyphs, {sum(kinds.values())} with more than one colour, {len(kinds)} kinds; marks with no visible colour: {len(hidden)} {Counter(h[2] for h in hidden)} {hidden[:6]}")
for k, n in kinds.most_common(40): print(f"{n:6}  {k[0]:22} {k[1]}  e.g. {', '.join(where[k][:3])}")
