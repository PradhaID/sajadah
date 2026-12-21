"""Check how all 604 pages are filled: same letters, exact width, and how much the letters change.

Usage: python3 check_fill.py DATA_DIR OUT_DIR new|old
"""
import sys
from collections import Counter
which = sys.argv.pop(3)
import draw_pages as dp

face, target = dp.Face(which), dp.TARGET[which]; name = face.tt.getGlyphName
base = lambda g: name(g).split(".")[0]
kinds, scales, gaps, wrong, steps, lengthened = Counter(), [], [], [], Counter(), Counter()
for p, page in enumerate(dp.LINES, 1):
    for i, line in enumerate(page):
        if not isinstance(line, list): continue
        text, colour = face.text(dp.line_words(line)); plain = face.run(text); natural = sum(x.x_advance for x in plain.glyph_positions)
        if not dp.full(p, line, natural, target): kinds["centred"] += 1; continue
        features, step, extra, scale = dp.fill(face, text, target); drawn = face.run(text, features, step)
        width, _ = face.shape(text, colour, features, step, extra)
        if [(base(g.codepoint), g.cluster) for g in plain.glyph_infos] != [(base(g.codepoint), g.cluster) for g in drawn.glyph_infos]: wrong.append(("letters", p, i + 1))
        if abs(width * scale - target) > 1: wrong.append(("width", p, i + 1, round(width * scale - target)))
        kinds["narrow" if step else "lengthened" if features else "spaces only" if scale == 1 else "scaled only"] += 1
        steps[step] += 1; lengthened[sum("cv02" in f or "cv03" in f or "cv01" in f and text[at] in "بتثكنىصضسشفقيئ" for at, f in features.items())] += bool(features)
        scales.append((round(scale, 3), p, i + 1)); gaps.append((round(max(extra.values(), default=0)), p, i + 1))
print(which, dict(kinds), "narrow steps", dict(sorted(steps.items())))
print("  scaled by over 1%:", sum(s[0] < .99 for s in scales), "over 5%:", sum(s[0] < .95 for s in scales), "tightest", sorted(scales)[:4])
print("  widest extra gap", sorted(gaps)[-4:], "lines with a gap over 300:", sum(g[0] > 300 for g in gaps))
print("  problems:", len(wrong), Counter(w[0] for w in wrong), wrong[:12])
