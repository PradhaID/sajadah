#!/usr/bin/env python3
"""Makes the Google Play pictures in store/: icon, banner, and screenshots with a line of text above them.

Usage: design/store.py RAW ROBOTO    RAW holds {id,en}-{read,ayah,...}.png, taken at 1080x2400 with the release build.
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


def shot(i, name, lang, text):
    w, h, r = 747, 1660, 44  # the screenshot at 1660 high; its lower edge runs off the picture
    magick("-size", "1080x1920", "gradient:#043526-#12805f",
           "-font", fonts / "Roboto-Medium.ttf", "-pointsize", 66, "-interline-spacing", 6, "-fill", "#fffcf5",
           "-gravity", "north", "-annotate", "+0+72", text,
           "(", raw / f"{lang}-{name}.png", "-resize", f"{w}x{h}!",
           "(", "-size", f"{w}x{h}", "xc:black", "-fill", "white", "-draw", f"roundrectangle 0,0 {w-1},{h+r} {r},{r}", ")",
           "-alpha", "off", "-compose", "copyopacity", "-composite", ")",
           "-compose", "over", "-gravity", "north", "-geometry", "+0+290", "-composite", *PLAIN, store / lang / f"{i}-{name}.png")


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
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(lambda a: shot(*a), [(i, s[0], lang, s[j]) for i, s in enumerate(SHOTS, 1) for j, lang in ((1, "id"), (2, "en"))]))
