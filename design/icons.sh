#!/bin/sh
# Makes the app's icon files from the SVGs here. Needs ImageMagick. The Android 8+ launcher icon is
# mobile/android/app/src/main/res/drawable/ic_launcher_*.xml, with the same paths.
set -eu
cd "$(dirname "$0")"
png() { magick -background none "msvg:$1" -resize "$2x$2" -strip -depth 8 "$3"; }
res=../mobile/android/app/src/main/res
for s in mdpi:48 hdpi:72 xhdpi:96 xxhdpi:144 xxxhdpi:192; do png icon.svg "${s#*:}" "$res/mipmap-${s%:*}/ic_launcher.png"; done
png icon.svg 256 ../mobile/assets/icon.png
ios=../mobile/ios/Runner/Assets.xcassets/AppIcon.appiconset
for f in "$ios"/*.png; do
  n=$(magick identify -format %w "$f")
  magick "msvg:icon-square.svg" -resize "${n}x$n" -alpha off -strip -depth 8 "$f"
done

# The website. Maskable icons keep the mark inside the middle 80%, whatever shape the phone cuts.
web=../internal/web/static
cp icon.svg "$web/icon.svg"
png icon.svg 96 "$web/favicon-96x96.png"
mask() { magick -background '#075640' "msvg:icon-square.svg" -resize "$(($1 * 86 / 100))x" -gravity center -extent "$1x$1" -alpha off -strip -depth 8 "$2"; }
mask 180 "$web/apple-touch-icon.png"; mask 192 "$web/icon-192.png"; mask 512 "$web/icon-512.png"
magick -background none "msvg:logo.svg" -trim +repage -resize 220x -strip -depth 8 "$web/share-logo.png"
magick -background none "msvg:icon.svg" -define icon:auto-resize=48,32,16 "$web/favicon.ico"

# The grounds of the share images. Run design/web.py first, which draws the scenery.
for f in ayah site; do
  magick \( -size 1200x230 gradient:'#04291f-#064333' \) \( -size 1200x400 gradient:'#064333-#12805f' \) -append \
    \( -size 1200x630 -background none "msvg:share-$f.svg" \) -composite -alpha off -strip -depth 8 "$web/share-$f.png"
done
