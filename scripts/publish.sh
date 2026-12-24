#!/bin/sh
# Builds the Linux release, tags the current commit and puts the files on a GitHub release.
# Usage: scripts/publish.sh v0.1.0      (needs gh, logged in; the work must be committed)
set -eu
tag=${1:?usage: scripts/publish.sh vX.Y.Z}
cd "$(dirname "$0")/.."
test -z "$(git status --porcelain)" || { echo "commit your changes first" >&2; exit 1; }
scripts/release.sh linux amd64
# Two servers can answer the same reader, so both processors must give pages the same version.
# Needs a Mac with Rosetta, which runs both.
version() { GOARCH=$1 go test -count=1 -v -run '^TestVersion$' ./internal/web | sed -n 's/.*version: //p'; }
arm=$(version arm64); amd=$(version amd64)
[ -n "$arm" ] && [ "$arm" = "$amd" ] || { echo "versions differ: arm64 '$arm', amd64 '$amd'" >&2; exit 1; }
echo "version $arm on both processors"
# The same tested code and content for both processors; only the program differs.
files=
for arch in amd64 arm64; do
	CGO_ENABLED=0 GOOS=linux GOARCH=$arch go build -trimpath -ldflags="-s -w" -o release/quran-server ./cmd/server
	( cd release && find . -type f ! -name SHA256SUMS | sort | xargs shasum -a 256 > SHA256SUMS )
	name=sajadah-linux-$arch.tar.gz
	COPYFILE_DISABLE=1 tar -C release --no-xattrs -czf "$name" .
	shasum -a 256 "$name" > "$name.sha256"
	files="$files $name $name.sha256"
done
git tag -a "$tag" -m "$tag" && git push origin main "$tag"
gh release create "$tag" $files --title "$tag" --notes "Website release $tag. Content $(cat release/content/manifest.json | python3 -c 'import json,sys;print(json.load(sys.stdin).get("version",""))'). Tajweed not yet reviewed by an ustadz."
rm $files
