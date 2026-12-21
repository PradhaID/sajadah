"""Packs the PNGs from scripts/icons.mjs into internal/web/static. Usage: python3 scripts/icons.py OUTDIR (needs Pillow)."""
import sys
from PIL import Image
src, d = sys.argv[1] + '/icon-', 'internal/web/static/'
Image.open(src + '256.png').save(d + 'favicon.ico', sizes=[(16, 16), (32, 32), (48, 48)])
for n, name in ((96, 'favicon-96x96.png'), (180, 'apple-touch-icon.png'), (192, 'icon-192.png'), (512, 'icon-512.png')):
    im = Image.open(f'{src}{n}.png')
    (im if n == 96 else im.convert('RGB')).save(d + name, optimize=True)
