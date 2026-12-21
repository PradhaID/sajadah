"""Find places where ink from two neighbouring lines meets, on all 604 pages.

Usage: python3 check_lines.py DATA_DIR OUT_DIR new|old   (lines 2.2 font sizes apart, as in draw_pages.py)
"""
import sys
from PIL import Image, ImageChops, ImageDraw
which = sys.argv.pop(3)
import draw_pages as dp

face = dp.Face(which); Q = 0.06; PITCH = dp.LINE / (dp.PX - 2 * dp.MARGIN)
lines = {(p, i): dp.place(face, p, l) for p, page in enumerate(dp.LINES, 1) for i, l in enumerate(page) if not (isinstance(l, str) and l[0] == "S")}
target = dp.TARGET[which]; pitch = PITCH * target; W, H = int(target * Q) + 40, int(3 * pitch * Q)


def ink(line, base):
    im = Image.new("1", (W, H)); d = ImageDraw.Draw(im); wide, left, items = line
    for g, x, y, _ in items:
        for c in dp.waqf.contours(g, face.outline(g)):
            d.polygon([((left + (x + a) * wide) * Q + 20, base - (y + b) * Q) for a, b in c], fill=1)
    return im


hits = []
for (p, i), line in lines.items():
    if (p, i + 1) in lines and ImageChops.logical_and(ink(line, 1.2 * pitch * Q), ink(lines[p, i + 1], 2.2 * pitch * Q)).getbbox(): hits.append((p, i + 1))
print(f"{which}: {len(lines)} text lines; pairs of lines that touch: {len(hits)} {hits[:40]}")
