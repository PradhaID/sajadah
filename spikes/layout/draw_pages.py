"""Draw sample 15-line pages in both Madina fonts, filled with the fonts' own wide and narrow letters.

Usage: python3 draw_pages.py DATA_DIR OUT_DIR [FLUTTER_ASSET_DIR]   (needs fonttools, brotli, uharfbuzz, pillow)
Colours come from ../rendering/pages.js and are not reviewed. Surah headings are placeholders.
"""
import json, pathlib, sys, unicodedata
import uharfbuzz as hb
from PIL import Image, ImageChops, ImageDraw
from fontTools.ttLib import TTFont

here = pathlib.Path(__file__).parent
sys.path.insert(0, str(here.parent / "rendering"))
import waqf
from justify import Stretch

data, out = map(pathlib.Path, sys.argv[1:3]); out.mkdir(parents=True, exist_ok=True)
shape_src = (here.parent / "rendering/shape.py").read_text(encoding="utf-8")
lib = {"__file__": str(here.parent / "rendering/shape.py"), "sys": sys}
argv, sys.argv = sys.argv, ["shape.py", str(data), str(out)]
exec(shape_src[:shape_src.index("for name, file in")], lib)  # colours, outlines and palette, without running it
sys.argv = argv
WORDS, PALETTE, PAGES = lib["WORDS"], lib["PALETTE"], lib["PAGES"]
LINES = json.loads((here / "lines.json").read_text())
FONTS = {"new": "madina.woff2", "old": "oldmadina.woff2"}

ayat = {}
for row in (data / "uth.txt").read_text(encoding="utf-8").splitlines():
    p = row.split("|")
    if len(p) != 3: continue
    key, at, words = (int(p[0]), int(p[1])), 0, []
    for w in WORDS.split(p[2]): words.append((w.rstrip(), at)); at += len(w)
    ayat[key] = words[4:] if key[1] == 1 and key[0] not in (1, 9) else words
order = list(ayat); basmala = ayat[1, 1]
colours = {(a["s"], a["a"]): {i: lib["colour"](r) for r, s, e in a["m"] for i in range(s, e)} for p in PAGES.values() for a in p}
starts = [tuple(l) for p in LINES for l in p if isinstance(l, list)] + [(115, 1, 0)]
following = dict(zip(starts, starts[1:]))


def number(n): return "\u06DD" + "".join(chr(0x660 + int(d)) for d in str(n))


def line_words(line):
    """[(text, colours by character)] for one line of lines.json."""
    if isinstance(line, str): return [(w, {}) for w, _ in basmala] if line[0] == "B" else []
    got, (s, a, w), stop = [], line, following[tuple(line)]
    while (s, a, w) < stop and (s, a) in ayat:
        words = ayat[s, a]
        if w < len(words):
            text, at = words[w]; c = colours.get((s, a), {})
            got.append((text, {i: c[at + i] for i in range(len(text)) if at + i in c})); w += 1
        else:
            got.append((number(a), {})); nxt = order.index((s, a)) + 1
            if nxt == len(order): break
            (s, a), w = order[nxt], 0
    return got


class Face:
    def __init__(self, name):
        self.name = name
        tt = TTFont(here.parent / "rendering/fonts" / FONTS[name]); tt.flavor = None
        listed = dict(tt.getBestCmap())
        for mark, drawn_as in ((0x6EA, 0x65C), (0x6EB, 0x6EC)):
            for t in tt["cmap"].tables:
                if t.isUnicode(): t.cmap[mark] = listed[drawn_as]
        path = out / f"{name}.sfnt"; tt.save(path)
        self.listed = listed
        self.tt, self.glyphs, self.outlines = tt, tt.getGlyphSet(), {}
        self.font = hb.Font(hb.Face(hb.Blob.from_file_path(str(path))))
        self.signs = {tt.getGlyphID(listed[c]) for c in range(0x6D6, 0x6DD)}; self.space = tt.getGlyphID("space")
        waqf._contours.clear()
        self.narrowed, self.widths, self.boxes = {0: self.glyphs}, {}, {}

    def outline(self, gid):
        """Outline of a glyph; ids from NARROW on are glyphs of the light font's narrower forms."""
        if gid not in self.outlines:
            step, plain = divmod(gid, NARROW)
            if step not in self.narrowed: self.narrowed[step] = self.tt.getGlyphSet(location={"SCLX": 100 - 2 * step})
            glyphs = self.narrowed[step]
            pen = lib["Outline"](glyphs); glyphs[self.tt.getGlyphName(plain)].draw(pen); self.outlines[gid] = pen.ops
        return self.outlines[gid]

    def box(self, gid):
        if gid not in self.boxes:
            pts = [p for c in waqf.contours(gid, self.outline(gid)) for p in c]
            self.boxes[gid] = (min(x for x, _ in pts), min(y for _, y in pts), max(x for x, _ in pts), max(y for _, y in pts)) if pts else None
        return self.boxes[gid]

    def is_mark(self, gid): return self.tt["hmtx"][self.tt.getGlyphName(gid % NARROW)][0] == 0

    def run(self, text, features=(), step=0):
        """Shape text. features: {position: {feature: value}}; step: how narrow the letters are."""
        b = hb.Buffer(); b.cluster_level = hb.BufferClusterLevel.MONOTONE_CHARACTERS
        b.add_str(text); b.guess_segment_properties()
        wanted = {}
        for i, f in dict(features).items():
            for tag, v in f.items(): wanted.setdefault(tag, []).append((i, i + 1, v))
        if step and self.name == "old" and "cv04" not in wanted: wanted["cv04"] = step
        if self.name == "new": self.font.set_variations({"SCLX": 100 - 2 * step})
        hb.shape(self.font, b, wanted)
        return b

    def width(self, text, features):
        key = text, tuple(sorted((i, tuple(sorted(f.items()))) for i, f in features.items()))
        if key not in self.widths: self.widths[key] = sum(p.x_advance for p in self.run(text, features).glyph_positions)
        return self.widths[key]

    def text(self, words):
        """The line as it is shaped, and the colour of each character."""
        text, colour = "", []
        for w, c in words:
            for pair, drawn_as in lib["MIM"].items(): w = w.replace(pair, drawn_as)
            if text: text += " "; colour.append(0)
            for i, ch in enumerate(w):
                if ch == " ":
                    if w[i - 1:i + 2] == "\u0652 \u06DC": ch = "\u034F"
                    elif "\u06D6" <= w[i + 1:i + 2] <= "\u06DC": continue
                text += ch; colour.append(c.get(i, 0))
        return text, colour

    def colour_of(self, gid, text, colour, start, end):
        chars = [i for i in range(start, end) if text[i] != " "]; found = [colour[i] for i in chars]
        if len(set(found)) < 2: return found[0]
        return lib["own_colour"](self.tt.getGlyphName(gid), [text[i] for i in chars], found, self.listed)

    def shape(self, text, colour, features=(), step=0, gaps=None):
        """Whole line: (advance, [[glyph, x, y, colour], ...]). gaps: {position of a space: extra width}."""
        b = self.run(text, features, step)
        cl = sorted({g.cluster for g in b.glyph_infos}); ends = dict(zip(cl, cl[1:] + [len(text)]))
        pen, items, shift = 0, [], step * NARROW if self.name == "new" else 0
        for g, p in zip(b.glyph_infos, b.glyph_positions):
            assert g.codepoint, "missing glyph"
            if text[g.cluster] == " ": pen += (gaps or {}).get(g.cluster, 0)
            else: items.append([g.codepoint + shift, pen + p.x_offset, p.y_offset, self.colour_of(g.codepoint, text, colour, g.cluster, ends[g.cluster])])
            pen += p.x_advance
        return pen, items


SAMPLES = [1, 2, 3, 19, 50, 187, 226, 236, 293, 440, 443, 570, 577, 604]  # 570 and 577 have the tightest lines
TARGET = {"new": 16950, "old": 16486}  # page width in font units: 80% of the full lines are no wider
APP_NAME = {"new": "madina", "old": "oldmadina"}
PX, MARGIN, LINE = 1080, 44, 132      # page width, side margin and line height in pixels
NARROW = 10000                        # glyph id + NARROW * step: the light font's letters, 2% narrower per step
STEPS = {"new": 10, "old": 5}         # how many steps narrower each font may go before the line is scaled


def overlap(face, a, b):
    """Shared ink of two placed glyphs, in pixels of 10 by 10 units."""
    A, B = face.box(a[0]), face.box(b[0])
    if not A or not B: return 0
    x0, x1 = max(a[1] + A[0], b[1] + B[0]), min(a[1] + A[2], b[1] + B[2])
    y0, y1 = max(a[2] + A[1], b[2] + B[1]), min(a[2] + A[3], b[2] + B[3])
    if x0 >= x1 or y0 >= y1: return 0
    ims = []
    for g, x, y, *_ in (a, b):
        im = Image.new("1", (int((x1 - x0) * .1) + 2, int((y1 - y0) * .1) + 2)); d = ImageDraw.Draw(im)
        for c in waqf.contours(g, face.outline(g)): d.polygon([((x + p - x0) * .1, (y + q - y0) * .1) for p, q in c], fill=1)
        ims.append(im)
    return ImageChops.logical_and(*ims).convert("L").histogram()[255]


def new_overlaps(face, flat, drawn, least=12):
    """Marks that touch a neighbour in the filled line but not at natural width: [(pixels, index, index)].

    Waqf signs are left out: place() raises them afterwards until they are clear.
    """
    assert len(flat) == len(drawn)
    return [(over, a, b) for a in range(len(flat)) for b in range(a + 1, min(a + 9, len(flat)))
            if (face.is_mark(drawn[a][0]) or face.is_mark(drawn[b][0])) and not {drawn[a][0] % NARROW, drawn[b][0] % NARROW} & face.signs
            and (over := overlap(face, drawn[a], drawn[b])) >= least > overlap(face, flat[a], flat[b])]


def narrow_by_letter(face, text, target):
    """Narrow the bold letters, but keep letters wider where their marks would touch. Same result as fill()."""
    none = [0] * len(text); flat = face.shape(text, none)[1]
    at = [g.cluster for g in face.run(text).glyph_infos if text[g.cluster] != " "]
    starts = [i for i, ch in enumerate(text) if not unicodedata.combining(ch) and ch != "\u034F"] + [len(text)]
    most = [STEPS["old"]] * len(text)  # how far each character may still be narrowed
    for step in range(1, STEPS["old"] + 1):
        while True:
            features = {i: {"cv04": min(step, m)} for i, m in enumerate(most) if m}
            touching = new_overlaps(face, flat, face.shape(text, none, features)[1])
            if not touching: break
            for _, a, b in touching:  # from the letter that carries the first mark to the end of the second letter
                first, last = sorted((at[a], at[b]))
                i, j = max(n for n, i in enumerate(starts) if i <= first), min(n for n, i in enumerate(starts) if i > last)
                while not (now := max(min(step, most[n]) for n in range(starts[i], starts[j]))):  # then widen the neighbours
                    assert i or j < len(starts) - 1, "marks touch at natural width"
                    i, j = max(0, i - 1), min(len(starts) - 1, j + 1)
                span = range(starts[i], starts[j])
                for i in span: most[i] = min(most[i], now - 1)
        width = sum(p.x_advance for p in face.run(text, features).glyph_positions)
        if width <= target * 1.01: break
    if width <= target: return features, step, share(text, target - width), 1
    return features, step, {}, target / width


def fill(face, text, target):
    """(features, narrow step, gaps, scale) that make the line exactly as wide as the page."""
    natural = sum(p.x_advance for p in face.run(text).glyph_positions)
    if natural > target:
        for step in range(STEPS[face.name] + 1):
            width = sum(p.x_advance for p in face.run(text, step=step).glyph_positions)
            if width <= target * 1.01: break
        if face.name == "old" and step: return narrow_by_letter(face, text, target)
        none = [0] * len(text); flat = face.shape(text, none)[1]
        while step and new_overlaps(face, flat, face.shape(text, none, {}, step)[1]):  # too narrow: marks would merge
            step -= 1; width = sum(p.x_advance for p in face.run(text, step=step).glyph_positions)
        if width <= target: return {}, step, share(text, target - width), 1
        return {}, step, {}, target / width
    first = share(text, target - natural, only_first=True)
    features = Stretch(text, natural + sum(first.values()), target, face.width).features if natural + sum(first.values()) < target else {}
    width = sum(p.x_advance for p in face.run(text, features).glyph_positions)
    return features, 0, share(text, max(0, target - width)), min(1, target / width)


def share(text, extra, only_first=False):
    """Widen the spaces: up to 100 units each and 200 next to an ayah number, then the rest equally."""
    room = {i: 200 if "\u06DD" == text[i + 1:i + 2] or text[i - 1] in "٠١٢٣٤٥٦٧٨٩" else 100 for i, ch in enumerate(text) if ch == " "}
    if not room: return {}
    part = min(1, extra / sum(room.values())); rest = 0 if only_first else extra - part * sum(room.values())
    return {i: part * v + rest / len(room) for i, v in room.items()}


def full(page, line, width, target):
    """Printed lines fill the page, except on pages 1 and 2 and where a surah ends with a short line."""
    if not isinstance(line, list) or page <= 2: return False
    nxt = following[tuple(line)]
    return nxt[0] == line[0] or width >= .72 * target


def place(face, page, line):
    """One text line, filled to the page width: (letter scale, left edge, [[glyph, x, y, colour], ...])."""
    target = TARGET[face.name]; text, colour = face.text(line_words(line))
    natural = sum(p.x_advance for p in face.run(text).glyph_positions)
    features, step, gaps, wide = fill(face, text, target) if full(page, line, natural, target) else ({}, 0, {}, 1)
    advance, items = face.shape(text, colour, features, step, gaps)
    for g in items: face.outline(g[0])
    for sign in sorted((g for g in items if g[0] % NARROW in face.signs), key=lambda g: g[2]):  # after the gaps are final
        sign[2] += waqf.lift(sign, None, (0, items), None, face.outlines)
    items = [[g, round(x), y, c] for g, x, y, c in items if face.outline(g)]
    return round(wide, 5), round((target - advance * wide) / 2, 1), items


def draw(face, page):
    """One page as SVG, and the same lines as data for the app."""
    k = (PX - 2 * MARGIN) / TARGET[face.name]; svg, lines = [], []
    for li, line in enumerate(LINES[page - 1]):
        y = 100 + li * LINE
        if isinstance(line, str) and line[0] == "S":
            lines.append(int(line[1:]))
            svg.append(f'<rect x="{MARGIN}" y="{y - 74}" width="{PX - 2 * MARGIN}" height="96" rx="10" fill="none" stroke="#999"/>'
                       f'<text x="{PX / 2}" y="{y - 16}" text-anchor="middle" font-family="sans-serif" font-size="30" fill="#777">Surah {line[1:]}</text>')
            continue
        wide, left, items = place(face, page, line); lines.append([wide, left, items])
        for gid, x, up, c in items:
            svg.append(f'<path fill="{PALETTE[c]}" transform="translate({MARGIN + (left + x * wide) * k:.3f} {y - up * k:.3f}) scale({k * wide:.7f} {-k:.7f})" d="{lib["svg_path"](face.outline(gid))}"/>')
    h = 100 + (len(LINES[page - 1]) - 1) * LINE + 80
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{PX}" height="{h}"><rect width="100%" height="100%" fill="#fff"/>{"".join(svg)}</svg>', lines


if __name__ == "__main__":
    for name in FONTS:
        face, target = Face(name), TARGET[name]
        pages = {}
        for page in SAMPLES:
            svg, pages[page] = draw(face, page)
            (out / f"line-{APP_NAME[name]}-{page}.svg").write_text(svg)
        if len(sys.argv) > 3:
            used = {g[0] for p in pages.values() for l in p if isinstance(l, list) for g in l[2]}
            (pathlib.Path(sys.argv[3]) / f"{APP_NAME[name]}-15.json").write_text(json.dumps(
                {"width": target, "outlines": {g: face.outline(g) for g in used}, "pages": pages}, separators=(",", ":")))
