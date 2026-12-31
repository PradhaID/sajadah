#!/usr/bin/env python3
"""Makes the Google Play pictures in store/: icon, banner, and screenshots with a line of text above them.

Usage: design/store.py RAW ROBOTO    RAW holds phone/, tablet-7/ and tablet-10/, each with {id,en}-{read,ayah,...}.png,
taken with the release build at 1080x2400 (density 420), 1200x1920 and 1600x2560 (density 320). A name that is missing is skipped.
ROBOTO is a folder with Roboto-Medium.ttf and Roboto-Regular.ttf (Flutter has them in its material_fonts cache).
Needs ImageMagick. Texts must not promise more than the app does."""
import subprocess, sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from web import box, lantern, mosque, moon, n, spark

raw, fonts = Path(sys.argv[1]), Path(sys.argv[2])
here = Path(__file__).resolve().parent
store = here.parent / "store"
SHOTS = [
    ("read", "Al-Quran dengan\nwarna tajwid", "The Quran with\ntajweed colours"),
    ("ayah", "Ketuk ayat untuk terjemahan\ndan catatan", "Tap an ayah for its translation\nand your notes"),
    ("prayer", "Jadwal salat\ndi tempat Anda", "Prayer times\nwhere you are"),
    ("qibla", "Kompas\narah kiblat", "Qibla\ncompass"),
    ("guide", "Kenali setiap\nhukum tajwid", "Get to know\neach tajweed rule"),
    ("waqf", "Kapan berhenti,\nkapan melanjutkan", "When to stop,\nwhen to continue"),
    ("learn", "Belajar bertahap\ndari huruf hijaiyah", "Learn step by step\nfrom the first letters"),
    ("home", "Gratis, tanpa iklan,\ntanpa akun", "Free, no ads,\nno account"),
]
PLAIN = ["-alpha", "off", "-strip", "-depth", "8"]


def magick(*a):
    subprocess.run(["magick", *map(str, a)], check=True)


# Picture width, screenshot width, its top, and whether it runs off the lower edge. Tablets lose the system's taskbar.
FORMS = {"phone": (1080, 747, 290, True), "tablet-7": (1080, 1000, 320, False), "tablet-10": (1440, 1333, 427, False)}
TASKBAR = 120


def shot(form, i, name, lang, text):
    W, w, top, runs_off = FORMS[form]
    src, H, k = raw / form / f"{lang}-{name}.png", W * 16 // 9, W / 1080
    sw, sh = map(int, subprocess.check_output(["magick", "identify", "-format", "%w %h", src], text=True).split())
    if form != "phone":
        sh -= TASKBAR
    h, r = round(w * sh / sw), round(44 * k)
    magick("-size", f"{W}x{H}", "gradient:#043526-#12805f",
           "-font", fonts / "Roboto-Medium.ttf", "-pointsize", 66 * k, "-interline-spacing", 6 * k, "-fill", "#fffcf5",
           "-gravity", "north", "-annotate", f"+0+{round(72 * k)}", text,
           "(", src, "-gravity", "northwest", "-crop", f"{sw}x{sh}+0+0", "+repage", "-resize", f"{w}x{h}!",
           "(", "-size", f"{w}x{h}", "xc:black", "-fill", "white", "-draw", f"roundrectangle 0,0 {w-1},{h-1+r*runs_off} {r},{r}", ")",
           "-alpha", "off", "-compose", "copyopacity", "-composite", ")",
           "-compose", "over", "-gravity", "north", "-geometry", f"+0+{top}", "-composite", *PLAIN, store / lang / form / f"{i}-{name}.png")


def banner(lang, line):
    # ImageMagick draws no SVG gradations, so the ground is its own and the lanterns have no glow.
    lamps = (lantern(722, 70, 26) + lantern(900, 44, 22)).replace('fill="url(#glow)"', 'fill="none"').replace('<path stroke=', '<path fill="none" stroke=')
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="500" viewBox="0 0 1024 500">'
           f'<path fill="#064333" d="{mosque(796, 500, 138)}"/>'
           f'<path fill="#e3c77c" transform="translate(600 105) scale(1.7)" d="{moon}{spark}"/>{lamps}</svg>')
    art = raw / f"banner-{lang}.svg"
    art.write_text(svg)
    magick("-size", "1024x500", "gradient:#043526-#12805f", "+size", "-background", "none", f"msvg:{art}", "-composite",
           "(", f"msvg:{here / 'icon.svg'}", "-resize", "120x120", ")", "-geometry", "+72+92", "-composite",
           "-font", fonts / "Roboto-Medium.ttf", "-fill", "#fffcf5", "-pointsize", 84, "-annotate", "+72+306", "Sajadah",
           "-font", fonts / "Roboto-Regular.ttf", "-fill", "#f6e3ab", "-pointsize", 30, "-annotate", "+74+362", line,
           *PLAIN, store / lang / "banner.png")


if __name__ == "__main__":
    # Google Play cuts the corners itself, so the icon fills the square.
    magick("-background", "#075640", f"msvg:{here / 'icon-square.svg'}", "-resize", "512x512", "-strip", "-depth", 8,
           f"PNG32:{store / 'icon.png'}")
    banner("id", "Quran, tajwid, jadwal salat & kiblat")
    banner("en", "Quran, tajweed, prayer times & qibla")
    jobs = []
    for form in FORMS:
        ready = [t for t in SHOTS if (raw / form / f"id-{t[0]}.png").exists()]
        jobs += [(form, i, t[0], lang, t[j]) for i, t in enumerate(ready, 1) for j, lang in ((1, "id"), (2, "en"))]
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(lambda a: shot(*a), jobs))
