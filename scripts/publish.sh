#!/bin/sh
# Builds the Linux release, tags the current commit and puts the files on a GitHub release.
# Usage: scripts/publish.sh v0.1.0      (needs gh, logged in; the work must be committed)
set -eu
tag=${1:?usage: scripts/publish.sh vX.Y.Z}
cd "$(dirname "$0")/.."
test -z "$(git status --porcelain)" || { echo "commit your changes first" >&2; exit 1; }
scripts/release.sh linux amd64
name=sajadah-linux-amd64.tar.gz
COPYFILE_DISABLE=1 tar -C release --no-xattrs -czf "$name" .
shasum -a 256 "$name" > "$name.sha256"
git tag -a "$tag" -m "$tag" && git push origin main "$tag"
gh release create "$tag" "$name" "$name.sha256" --title "$tag" --notes "Website release $tag. Content $(cat release/content/manifest.json | python3 -c 'import json,sys;print(json.load(sys.stdin).get("version",""))'). Tajweed not yet reviewed by an ustadz."
rm "$name" "$name.sha256"
