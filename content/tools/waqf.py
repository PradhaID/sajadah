"""Raise waqf and saktah signs that touch, or nearly touch, the letters and marks around them.

A word is (advance, [[glyph id, x, y, ...], ...]) in font units. Outlines are the flat numbers from mushaf.py.
"""
from PIL import Image, ImageChops, ImageDraw, ImageFilter

Q = 0.2         # pixels per font unit
CLEAR = 4       # keep this many pixels (20 units, 2% of the font size) free around a sign
STEP, LIMIT = 10, 600
_contours = {}


def contours(gid, ops):
    if gid not in _contours:
        out, cur, i = [], [], 0
        while i < len(ops):
            op = ops[i]; n = (2, 2, 4, 6, 0)[op]; a = ops[i + 1:i + 1 + n]; i += 1 + n
            if op == 0: cur = [tuple(a)]
            elif op == 1: cur.append(tuple(a))
            elif op == 4:
                if len(cur) > 2: out.append(cur)
            else:
                p = [cur[-1]] + [tuple(a[j:j + 2]) for j in range(0, n, 2)]
                for u in (k / 8 for k in range(1, 9)):
                    q = p
                    while len(q) > 1: q = [tuple((1 - u) * s + u * t for s, t in zip(c, d)) for c, d in zip(q, q[1:])]
                    cur.append(q[0])
        _contours[gid] = out
    return _contours[gid]


def lift(sign, before, word, after, outlines, clear=CLEAR):
    """How far `sign`, one of the glyphs in `word`, must rise to be clear of everything near it. 0 when it is fine already."""
    width, items = word
    around = [g for g in items if g is not sign]
    if before: around += [[g[0], g[1] + width, g[2]] for g in before[1]]
    if after: around += [[g[0], g[1] - after[0], g[2]] for g in after[1]]
    pts = [(x + sign[1], y + sign[2]) for c in contours(sign[0], outlines[sign[0]]) for x, y in c]
    pad = CLEAR / Q + 10
    x0, x1 = min(x for x, _ in pts) - pad, max(x for x, _ in pts) + pad
    y0, y1 = min(y for _, y in pts) - pad, max(y for _, y in pts) + pad
    size = int((x1 - x0) * Q) + 1, int((y1 - y0 + LIMIT) * Q) + 1

    def ink(glyphs):
        im = Image.new("L", size); d = ImageDraw.Draw(im)
        for gid, x, y, *_ in glyphs:
            for c in contours(gid, outlines[gid]): d.polygon([((px + x - x0) * Q, (py + y - y0) * Q) for px, py in c], fill=255)
        return im

    own, rest = ink([sign]), ink(around)
    if clear: own = own.filter(ImageFilter.MaxFilter(2 * clear + 1))
    for up in range(0, LIMIT, STEP):
        moved = Image.new("L", size); moved.paste(own, (0, round(up * Q)))
        if not ImageChops.multiply(moved, rest).getbbox(): return up
    raise SystemExit(f"waqf sign cannot be cleared within {LIMIT} units")
