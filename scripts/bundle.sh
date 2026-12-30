#!/bin/sh
# Builds the Google Play bundle, signed with the owner's upload key (docs/PLAY.md).
# Usage: scripts/bundle.sh
set -eu
cd "$(dirname "$0")/../mobile"
test -f android/key.properties || { echo "android/key.properties is missing: see docs/PLAY.md, step 1" >&2; exit 1; }
version=$(sed -n 's/^version: //p' pubspec.yaml)
flutter analyze
flutter test
flutter build appbundle --release
aab=build/app/outputs/bundle/release/app-release.aab
owner=$(keytool -printcert -jarfile "$aab" | grep -m1 -E 'Owner|Pemilik' || true)
case $owner in
	'' | *'Android Debug'*) echo "the bundle is not signed with the upload key: '$owner'" >&2; exit 1 ;;
esac
mkdir -p ../build/play
out=../build/play/sajadah-$version.aab
cp "$aab" "$out"
echo "$owner"
shasum -a 256 "$out"
