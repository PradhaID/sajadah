"""Shape Quran lines ahead of time with the two Madina fonts, filled like the printed page.

Used by draw_pages.py and review_report.py. Nothing here changes Quran text or decides tajweed.
Needs fonttools, brotli, uharfbuzz and pillow (versions in requirements.txt).
"""
import io, pathlib, re, unicodedata
import uharfbuzz as hb
from PIL import Image, ImageChops, ImageDraw
from fontTools.pens.basePen import BasePen
from fontTools.ttLib import TTFont
import waqf
from justify import Stretch

ROOT = pathlib.Path(__file__).resolve().parents[2]
FONTS = {"new": "madina.woff2", "old": "oldmadina.woff2"}  # light and bold
WORDS = re.compile(r"(?<= )(?![\u06D6-\u06DC])")  # keep a waqf or saktah sign with the word before it
# Marks the fonts can draw but do not list under Tanzil's code point. The fonts' makers write 11:41 with U+065C and
# 12:11 with U+06EC. The text is never changed.
SAME_MARK = {0x06EA: 0x065C, 0x06EB: 0x06EC}
# Tanzil writes a full tanween before a small mim (iqlab). Both Madina fonts only have room for a single
# vowel there, and their makers write these words that way. Drawn that way too; the text is never changed.
MIM = {"\u064B\u06E2": "\u064E\u06E2", "\u064C\u06E2": "\u064F\u06E2", "\u064D\u06ED": "\u0650\u06ED"}
TARGET = {"new": 16950, "old": 16486}  # page width in font units: 80% of the full lines are no wider
NARROW = 10000                        # glyph id + NARROW * step: the light font's letters, 2% narrower per step
STEPS = {"new": 10, "old": 5}         # how many steps narrower each font may go before the line is scaled


def number(n): return "\u06DD" + "".join(chr(0x660 + int(d)) for d in str(n))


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


class Face:
    def __init__(self, name):
        self.name = name
        tt = TTFont(ROOT / "content/sources/fonts" / FONTS[name]); tt.flavor = None
        listed = dict(tt.getBestCmap())
        for mark, drawn_as in SAME_MARK.items():
            if mark in listed: raise SystemExit(f"{name} now has U+{mark:04X}: remove it from SAME_MARK")
            for t in tt["cmap"].tables:
                if t.isUnicode(): t.cmap[mark] = listed[drawn_as]
        sfnt = io.BytesIO(); tt.save(sfnt)
        self.listed = listed
        self.tt, self.glyphs, self.outlines = tt, tt.getGlyphSet(), {}
        self.font = hb.Font(hb.Face(hb.Blob(sfnt.getvalue())))
        self.signs = {tt.getGlyphID(listed[c]) for c in range(0x6D6, 0x6DD)}; self.space = tt.getGlyphID("space")
        waqf._contours.clear()
        self.narrowed, self.widths, self.boxes = {0: self.glyphs}, {}, {}

    def outline(self, gid):
        """Outline of a glyph; ids from NARROW on are glyphs of the light font's narrower forms."""
        if gid not in self.outlines:
            step, plain = divmod(gid, NARROW)
            if step not in self.narrowed: self.narrowed[step] = self.tt.getGlyphSet(location={"SCLX": 100 - 2 * step})
            glyphs = self.narrowed[step]
            pen = Outline(glyphs); glyphs[self.tt.getGlyphName(plain)].draw(pen); self.outlines[gid] = pen.ops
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
        """The line as it is shaped, and the tajweed mark of each character (0: none)."""
        text, colour = "", []
        for w, c in words:
            for pair, drawn_as in MIM.items(): w = w.replace(pair, drawn_as)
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
        return own_colour(self.tt.getGlyphName(gid), [text[i] for i in chars], found, self.listed)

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


def full(page, line, nxt, width, target):
    """Printed lines fill the page, except on pages 1 and 2 and where a surah ends with a short line."""
    if not isinstance(line, list) or page <= 2: return False
    return nxt[0] == line[0] or width >= .72 * target


def check_letters(face, text, features, step):
    """Filling a line may only choose other forms of the same letters, in the same order."""
    name = lambda g: (face.tt.getGlyphName(g.codepoint).split(".")[0], g.cluster)
    assert [name(g) for g in face.run(text).glyph_infos] == [name(g) for g in face.run(text, features, step).glyph_infos], "letters changed"


def place(face, page, line, nxt, words):
    """One text line, filled to the page width: (letter scale, left edge, [[glyph, x, y, mark, word], ...]).

    words: [(text, {position: mark})]; nxt: where the next line starts, to know if a surah ends here.
    """
    target = TARGET[face.name]; text, colour = face.text(words)
    natural = sum(p.x_advance for p in face.run(text).glyph_positions)
    features, step, gaps, wide = fill(face, text, target) if full(page, line, nxt, natural, target) else ({}, 0, {}, 1)
    advance, items = face.shape(text, colour, features, step, gaps)
    check_letters(face, text, features, step)
    of_word = [text.count(" ", 0, g.cluster) for g in face.run(text, features, step).glyph_infos if text[g.cluster] != " "]
    assert len(of_word) == len(items) and max(of_word, default=0) < len(words)
    if full(page, line, nxt, natural, target): assert abs(advance * wide - target) <= 1, "the line does not fill the page"
    for g, w in zip(items, of_word): g.append(w)
    for g in items: face.outline(g[0])
    for sign in sorted((g for g in items if g[0] % NARROW in face.signs), key=lambda g: g[2]):  # after the gaps are final
        sign[2] += waqf.lift(sign, None, (0, items), None, face.outlines)
    items = [[g, round(x), y, c, w] for g, x, y, c, w in items if face.outline(g)]
    return round(wide, 5), round((target - advance * wide) / 2, 1), items
