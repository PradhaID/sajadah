"""Find marks that touch something in a filled line but did not at natural width.

Usage: python3 check_marks.py DATA_DIR OUT_DIR new|old PART PARTS   (every PARTS-th page, from PART)
"""
import sys
which, part, parts = sys.argv.pop(3), int(sys.argv.pop(3)), int(sys.argv.pop(3))
import draw_pages as dp

face, target = dp.Face(which), dp.TARGET[which]
found, lines = [], 0
for p in range(part + 1, 605, parts):
    for i, line in enumerate(dp.LINES[p - 1]):
        if not isinstance(line, list): continue
        text, colour = face.text(dp.line_words(line)); natural = sum(g.x_advance for g in face.run(text).glyph_positions)
        if not dp.full(p, line, natural, target): continue
        lines += 1; features, step, gaps, _ = dp.fill(face, text, target)
        flat, drawn = face.shape(text, colour)[1], face.shape(text, colour, features, step, gaps)[1]
        placed = dp.place(face, p, line)[2]  # as drawn, with the waqf signs raised
        for sign in (g for g in placed if g[0] % dp.NARROW in face.signs):
            over = max((dp.overlap(face, sign, g) for g in placed if g is not sign), default=0)
            if over: found.append((over, p, i + 1, "waqf sign", face.tt.getGlyphName(sign[0] % dp.NARROW)))
        for over, a, b in dp.new_overlaps(face, flat, drawn):
            found.append((over, p, i + 1, "narrow" if step else "wide", *(face.tt.getGlyphName(drawn[n][0] % dp.NARROW) for n in (a, b))))
print(which, part, "lines", lines, "new overlaps", len(found))
for f in sorted(found, reverse=True): print("  ", *f)
