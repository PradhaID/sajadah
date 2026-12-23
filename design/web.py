#!/usr/bin/env python3
"""Draws the website's header art, with the same shapes as mobile/lib/ui/scene.dart. Run it from any folder."""
from math import cos, pi, sin
from pathlib import Path

web = Path(__file__).resolve().parent.parent / "internal/web"
n = lambda v: f"{v:.1f}".rstrip("0").rstrip(".")


def dome(x, y, w):
    h = w * .62
    p = lambda a, b: f"{n(a)} {n(b)}"
    return (f"M{p(x-w/2, y)}C{p(x-w*.62, y-h*.55)} {p(x-w*.2, y-h*.8)} {p(x, y-h*1.1)}"
            f"C{p(x+w*.2, y-h*.8)} {p(x+w*.62, y-h*.55)} {p(x+w/2, y)}Z"
            f"M{p(x-.7, y-h*1.4)}h1.4v{n(h*.45)}h-1.4z"
            f"M{p(x-1.8, y-h*1.4)}a1.8 1.8 0 1 0 3.6 0a1.8 1.8 0 1 0 -3.6 0z")


def box(l, t, r, b):
    return f"M{n(l)} {n(t)}H{n(r)}V{n(b)}H{n(l)}Z"


def mosque(x, b, u):
    d = box(x-u*1.25, b-u*.5, x+u*1.25, b) + box(x-u*.5, b-u*.72, x+u*.5, b-u*.4) + dome(x, b-u*.72, u)
    for s in (-1, 1):
        d += dome(x+s*u*.82, b-u*.5, u*.46)
        m, h, w = x+s*u*1.42, u*1.75, u*.13
        d += box(m-w/2, b-h*.8, m+w/2, b) + box(m-w*.85, b-h*.6, m+w*.85, b-h*.57)
        d += box(m-w*.85, b-h*.82, m+w*.85, b-h*.79) + dome(m, b-h*.82, w*1.15)
    return d


def lantern(x, cord, s):
    return (f'<g transform="translate({n(x)} {n(cord)})"><circle cy="{n(s*.95)}" r="{n(s*1.5)}" fill="url(#glow)"/>'
            f'<path fill="#f6e3ab" stroke="#e3c77c" d="M{n(-s*.34)} {n(s*.5)}H{n(s*.34)}L{n(s*.5)} {n(s*.95)}L{n(s*.3)} {n(s*1.45)}H{n(-s*.3)}L{n(-s*.5)} {n(s*.95)}Z'
            f'M0 {n(s*.5)}V{n(s*1.45)}M{n(-s*.5)} {n(s*.95)}H{n(s*.5)}"/>'
            f'<path stroke="#e3c77c" d="M0 {n(-cord)}V0M0 {n(s*1.5)}V{n(s*1.85)}"/>'
            f'<path fill="#e3c77c" d="M{n(-s*.4)} {n(s*.5)}Q{n(-s*.3)} {n(s*.15)} 0 0Q{n(s*.3)} {n(s*.15)} {n(s*.4)} {n(s*.5)}Z{box(-s*.36, s*1.45, s*.36, s*1.56)}"/></g>')


# One eight-pointed star whose points touch the tile's edges; the gaps between tiles are crosses.
star = "L".join(f"{n(23+sin(i*pi/8)*r)} {n(23-cos(i*pi/8)*r)}" for i in range(16) for r in [23 if i % 2 == 0 else 23*.765])
(web / "static/pattern.svg").write_text(
    '<svg xmlns="http://www.w3.org/2000/svg" width="46" height="46" viewBox="0 0 46 46">'
    f'<path fill="none" stroke="#c5a04b" stroke-opacity=".24" d="M{star}Z"/></svg>\n')

r = 19
moon = f"M{n(r*.62)} {n(-r*.8)}A{r} {r} 0 1 0 {n(r*.86)} {n(r*.5)}A{n(r*.84)} {n(r*.84)} 0 1 1 {n(r*.62)} {n(-r*.8)}Z"
c, a = (r*.62, -r*.12), r*.34
spark = f"M{n(c[0])} {n(c[1]-a)}Q{n(c[0])} {n(c[1])} {n(c[0]+a)} {n(c[1])}Q{n(c[0])} {n(c[1])} {n(c[0])} {n(c[1]+a)}Q{n(c[0])} {n(c[1])} {n(c[0]-a)} {n(c[1])}Q{n(c[0])} {n(c[1])} {n(c[0])} {n(c[1]-a)}Z"
(web / "templates/scene.html").write_text(
    '{{/* Made by design/web.py. Decoration only: hidden from screen readers. */}}{{define "scene"}}'
    '<svg class="scene-sky" viewBox="0 0 230 90" width="230" height="90" aria-hidden="true"><defs><radialGradient id="glow">'
    '<stop stop-color="#e3c77c" stop-opacity=".45"/><stop offset="1" stop-color="#e3c77c" stop-opacity="0"/></radialGradient></defs>'
    + lantern(28, 34, 20) + f'<path fill="#e3c77c" transform="translate(92 42)" d="{moon}{spark}"/>' + lantern(156, 20, 16) + lantern(196, 8, 14)
    + '</svg><svg class="scene-mosque" viewBox="0 0 306 190" width="306" height="190" aria-hidden="true">'
    f'<path d="{mosque(153, 190, 100)}"/></svg>{{{{end}}}}\n')

# The scenery of the share images (internal/web/share.go), as flat shapes; design/icons.sh puts it on a gradation.
# On an ayah's image the lanterns hang from the paper card, which ends at y 512; the site's image has the whole height.
def share(name, lights, mx, u, moon_at, scale):
    sky = "".join(f'<g transform="translate(0 {top})">{lantern(x, cord, s)}<path fill="#e3c77c" d="{box(x-1, 0, x+1, cord+1)}"/></g>' for x, top, cord, s in lights).replace('fill="url(#glow)"', 'fill="none"')
    stars = "".join(f'<path fill="none" stroke="#c5a04b" stroke-opacity=".2" transform="translate({x} {y})" d="M{star}Z"/>' for y in range(0, 630, 46) for x in range(2, 1200, 46))
    (Path(__file__).parent / name).write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="630" viewBox="0 0 1200 630">{stars}'
        f'<path fill="#04291f" d="{mosque(mx, 630, u)}"/><g fill="none">{sky}</g>'
        f'<path fill="#e3c77c" transform="translate({moon_at[0]} {moon_at[1]}) scale({scale})" d="{moon}{spark}"/></svg>\n')


share("share-ayah.svg", [(84, 512, 24, 26), (278, 512, 14, 20), (338, 512, 30, 17)], 1036, 58, (184, 570), 1.35)
share("share-site.svg", [(120, 0, 130, 62), (400, 0, 70, 46), (505, 0, 34, 36)], 976, 138, (270, 190), 3)
