"""Shape text ahead of time: write coloured-glyph SVG pages and the Flutter test data, then size the full Quran.

Usage: python3 shape.py DATA_DIR OUT_DIR [FLUTTER_ASSET_DIR]   (needs fonttools, brotli, uharfbuzz)

The SVG pages and the Flutter data come from the same shaping pass, so they can be compared.
An ayah with a glyph missing from the font is left out and reported, never drawn incomplete.
"""
import gzip, json, pathlib, re, struct, sys, time
import uharfbuzz as hb
from fontTools.pens.basePen import BasePen
from fontTools.ttLib import TTFont
import waqf

here = pathlib.Path(__file__).parent
data, out = map(pathlib.Path, sys.argv[1:3])
assets = pathlib.Path(sys.argv[3]) if len(sys.argv) > 3 else None
out.mkdir(parents=True, exist_ok=True)
src = (here / "pages.js").read_text(encoding="utf-8")
PAGES = json.loads(src[src.index("=") + 1:src.rindex(";")])
WORDS = re.compile(r"(?<= )(?![\u06D6-\u06DC])")  # keep a waqf or saktah sign with the word before it
PALETTE = ["#111111", "#8c8c8c", "#e6002e", "#00a03c", "#b01eff", "#e06a00", "#0093b0", "#0a5cff"]
# Marks the font can draw but does not list under Tanzil's code point. The text is never changed.
# The font's makers write 11:41 with U+065C and 12:11 with U+06EC, and draw both as filled dots
# (Old Madina draws 11:41 as a hollow diamond, like the older print).
SAME_MARK = {"madina": {0x06EA: 0x065C, 0x06EB: 0x06EC}, "oldmadina": {0x06EA: 0x065C, 0x06EB: 0x06EC}, "amiri": {}}
# Tanzil writes a space before a waqf or saktah sign. DigitalKhatt only places the sign above the word when it
# directly follows the letter, so that space is skipped while shaping. The text is never changed.
SIGN_GAP = re.compile(r" (?=[\u06D6-\u06DC])")
JOIN_WAQF = {"madina": True, "oldmadina": True, "amiri": False}
# Tanzil writes a full tanween before a small mim (iqlab). Both Madina fonts only have room for a single
# vowel there, and their makers write these words that way. Drawn that way too; the text is never changed.
MIM = {"\u064B\u06E2": "\u064E\u06E2", "\u064C\u06E2": "\u064F\u06E2", "\u064D\u06ED": "\u0650\u06ED"}
WIDTH, MARGIN, SIZE, FIRST_LINE, LINE = 1520, 60, 68, 90, 150


def colour(rule):
    if rule in ("silent", "hamzat_wasl", "lam_shamsiyyah"): return 1
    if rule in ("ghunnah", "idghaam_shafawi"): return 2
    for start, c in (("ikhfa", 3), ("madd", 4), ("idgh", 5), ("iqlab", 6), ("qalq", 7)):
        if rule.startswith(start): return c
    raise ValueError(rule)


def own_colour(glyph, chars, colours, listed):
    """Colour of one glyph when it was shaped together with other characters, e.g. a tanween on a hamza.

    A mark takes the colour of its own character. Anything else takes that of the first one, the letter.
    So the tajweed data decides, and a rule on a mark does not spill over to the letter below it.
    """
    root = glyph.split(".")[0]
    for ch, c in zip(chars, colours):
        if listed.get(ord(ch), "").split(".")[0] == root: return c
    return colours[0]


class Outline(BasePen):
    """Record an outline as flat numbers: 0 move, 1 line, 2 quadratic, 3 cubic, 4 close."""
    def __init__(self, glyphs): super().__init__(glyphs); self.ops = []
    def add(self, op, *pts): self.ops += [op, *(round(v) for p in pts for v in p)]
    def _moveTo(self, p): self.add(0, p)
    def _lineTo(self, p): self.add(1, p)
    def _qCurveToOne(self, a, b): self.add(2, a, b)
    def _curveToOne(self, a, b, c): self.add(3, a, b, c)
    def _closePath(self): self.add(4)
    def _endPath(self): pass


def svg_path(ops):
    d, i = [], 0
    while i < len(ops):
        n = (2, 2, 4, 6, 0)[ops[i]]
        d.append("MLQCZ"[ops[i]] + " ".join(map(str, ops[i + 1:i + 1 + n]))); i += 1 + n
    return "".join(d)


for name, file in (("madina", "madina.woff2"), ("oldmadina", "oldmadina.woff2"), ("amiri", "AmiriQuran.ttf")):
    tt = TTFont(here / "fonts" / file); tt.flavor = None
    listed = dict(tt.getBestCmap())
    for mark, drawn_as in SAME_MARK[name].items():
        if mark in listed: raise SystemExit(f"{name} now has U+{mark:04X}: remove it from SAME_MARK")
        for table in tt["cmap"].tables:
            if table.isUnicode(): table.cmap[mark] = listed[drawn_as]
    plain = out / f"{name}.sfnt"; tt.save(plain)
    font = hb.Font(hb.Face(hb.Blob.from_file_path(str(plain))))
    waqf._contours.clear()  # glyph numbers differ between fonts
    glyphs = tt.getGlyphSet(); k = SIZE / font.face.upem

    def shape(word):
        b = hb.Buffer(); b.cluster_level = hb.BufferClusterLevel.MONOTONE_CHARACTERS
        word = word.rstrip()
        gaps = {m.start() for m in SIGN_GAP.finditer(word)} if JOIN_WAQF[name] else set()
        # A saktah sign after a sukun: an invisible joiner keeps the sukun on its letter, not on the sign.
        # The font's makers write these words the same way.
        for i in [i for i in gaps if word[i - 1:i + 2] == "\u0652 \u06DC"]:
            word = word[:i] + "\u034F" + word[i + 1:]; gaps.remove(i)
        if JOIN_WAQF[name]:
            for pair, drawn_as in MIM.items(): word = word.replace(pair, drawn_as)
        kept = [i for i in range(len(word) + 1) if i not in gaps]  # where each shaped character came from
        b.add_str("".join(word[i] for i in kept[:-1]) + " ")
        b.guess_segment_properties(); hb.shape(font, b)
        # (glyph id, index in the original word) and positions
        return [(g.codepoint, kept[g.cluster]) for g in b.glyph_infos], b.glyph_positions

    def outline(gid):
        pen = Outline(glyphs); glyphs[tt.getGlyphName(gid)].draw(pen)
        return pen.ops

    signs = {tt.getGlyphID(tt.getBestCmap()[c]) for c in range(0x6D6, 0x6DD)} if JOIN_WAQF[name] else set()

    def raise_signs(words):
        """Lift waqf signs clear of nearby ink. Returns how far each word's sign moved."""
        lifts = []
        for i, word in enumerate(words):
            near = words[i - 1] if i else None, words[i + 1] if i + 1 < len(words) else None
            for sign in sorted((g for g in word[1] if g[0] in signs), key=lambda g: g[2]):  # lowest first
                up = waqf.lift(sign, near[0], word, near[1], outlines)
                sign[2] += up; lifts.append(up)
        return lifts

    total = mixed = 0
    outlines, export = {}, {}
    for page, ayat in PAGES.items():
        words, left_out = [], []
        for ayah in ayat:
            colours = {i: colour(r) for r, s, e in ayah["m"] for i in range(s, e)}
            at, shaped = 0, []
            for word in WORDS.split(ayah["t"]):
                infos, pos = shape(word)
                starts = sorted({at_char for _, at_char in infos}); ends = dict(zip(starts, starts[1:] + [len(word)]))
                pen, items = 0, []
                for (gid, at_char), p in zip(infos, pos):
                    # In text order, so the choice for a glyph covering several colours never varies.
                    chars = [i for i in range(at_char, ends[at_char]) if word[i] != " "]
                    found = [colours.get(at + i, 0) for i in chars]
                    if len(set(found)) > 1 and name != "amiri":  # Amiri names its glyphs differently
                        found = [own_colour(tt.getGlyphName(gid), [MIM.get(word[i:i + 2], word[i])[0] for i in chars], found, listed)]
                        mixed += 1
                    total += 1
                    if gid not in outlines: outlines[gid] = outline(gid)
                    if gid == 0 or outlines[gid]:
                        items.append([gid, pen + p.x_offset, p.y_offset, next((c for c in found if c), 0)])
                    pen += p.x_advance
                shaped.append([pen, items]); at += len(word)
            if any(g[0] == 0 for _, items in shaped for g in items): left_out.append(f'{ayah["s"]}:{ayah["a"]}')
            else: raise_signs(shaped); words += shaped
        export[page] = {"words": words, "left_out": left_out}
        if left_out: print(f"{name} page {page}: LEFT OUT, glyph missing from font: {', '.join(left_out)}")

        x, y, svg = WIDTH - MARGIN, FIRST_LINE, []
        for advance, items in words:
            if x - advance * k < MARGIN: x, y = WIDTH - MARGIN, y + LINE
            x -= advance * k
            for gid, gx, gy, c in items:
                svg.append(f'<path fill="{PALETTE[c]}" transform="translate({x + gx * k:.3f} {y - gy * k:.3f}) scale({k:.6f} {-k:.6f})" d="{svg_path(outlines[gid])}"/>')
        (out / f"glyph-{name}-{page}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{y + 80}"><rect width="100%" height="100%" fill="#fff"/>{"".join(svg)}</svg>')
    if assets and name != "amiri":  # the app offers the two Madina weights
        assets.mkdir(parents=True, exist_ok=True)
        outlines.pop(0, None)
        (assets / f"{name}.json").write_text(json.dumps(
            {"upem": font.face.upem, "palette": PALETTE, "outlines": outlines, "pages": export}, separators=(",", ":")))

    bottom = {}
    t0, used, blob, distinct, missing = time.time(), set(), bytearray(), set(), []
    count, lifts, tight, top, low = 0, [], [], 0, 0
    for line in (data / "uth.txt").read_text(encoding="utf-8").splitlines():
        p = line.split("|")
        if len(p) != 3: continue
        ayah = []
        for word in WORDS.split(p[2]):
            infos, pos = shape(word); pen, items = 0, []
            if any(gid == 0 for gid, _ in infos): missing.append(f"{p[0]}:{p[1]}")
            for (gid, at_char), q in zip(infos, pos):
                if gid not in outlines: outlines[gid] = outline(gid)
                if gid not in bottom: bottom[gid] = min((y for c in waqf.contours(gid, outlines[gid]) for _, y in c), default=0)
                used.add(gid); items.append([gid, pen + q.x_offset, q.y_offset, at_char, q.x_advance, q.x_offset]); pen += q.x_advance
            ayah.append([pen, items])
        moved = raise_signs(ayah)
        lifts += [up for up in moved if up]; count += len(moved)
        for i, word in enumerate(ayah):
            for sign in (g for g in word[1] if g[0] in signs):  # check the finished positions for real contact
                top = max(top, sign[2] + max(y for c in waqf.contours(sign[0], outlines[sign[0]]) for _, y in c))
                if waqf.lift(sign, ayah[i - 1] if i else None, word, ayah[i + 1] if i + 1 < len(ayah) else None, outlines, clear=0):
                    tight.append(f"{p[0]}:{p[1]}")
            low = min([low] + [g[2] + bottom[g[0]] for g in word[1]])
            if (key := json.dumps(word)) not in distinct:
                distinct.add(key)
                for gid, _, y, at_char, advance, dx in word[1]: blob += struct.pack("<HHhhh", gid, at_char, advance, dx, y)
    if tight: raise SystemExit(f"{name}: waqf or saktah signs still touching: {tight}")
    paths = json.dumps({g: svg_path(outlines[g]) for g in sorted(used)}).encode()
    print(f"{name}: test glyphs {total}, covering more than one colour {mixed}; full Quran: {len(distinct)} distinct words, "
          f"{len(used)} distinct glyphs, positions {len(gzip.compress(blob, 9)) // 1024} KB gzip, "
          f"outlines {len(gzip.compress(paths, 9)) // 1024} KB gzip, {time.time() - t0:.1f}s; missing glyphs first seen in: {missing or 'none'}")
    if signs:
        print(f"{name}: {count} waqf and saktah signs, none touching; {len(lifts)} raised, by {sorted(lifts)[len(lifts) // 2]} units typically "
              f"and {max(lifts)} at most; highest sign {top:.0f} units; lowest ink {low:.0f} units; lines are {LINE / k:.0f} apart")
