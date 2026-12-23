#!/bin/sh
# Makes release/ : the server for one system plus the content it serves, ready to copy to a host.
# Usage: scripts/release.sh [GOOS] [GOARCH]   (default linux amd64)
# Run go run ./cmd/build-content first. This script rebuilds the CSS and script, runs the tests, and packs.
set -eu
os=${1:-linux}; arch=${2:-amd64}
cd "$(dirname "$0")/.."
test -f build/content/manifest.json || { echo "build/content is missing: run go run ./cmd/build-content" >&2; exit 1; }
gofmt -l internal cmd | grep . && { echo "run gofmt first" >&2; exit 1; }
npm run build >/dev/null
npm test >/dev/null
go vet ./...
go test ./...
rm -rf release
mkdir -p release
CGO_ENABLED=0 GOOS=$os GOARCH=$arch go build -trimpath -ldflags="-s -w" -o release/quran-server ./cmd/server
cp -R build/content release/content
( cd release && find . -type f ! -name SHA256SUMS | sort | xargs shasum -a 256 > SHA256SUMS )
cat > release/README.txt <<'TXT'
Run:  PORT=8080 ./quran-server -content content
Serve it behind a proxy that adds HTTPS (Caddy, nginx, or the host's own).
Check: curl localhost:8080/healthz  prints the content version.
Verify the files: shasum -a 256 -c SHA256SUMS
TXT
echo "release/ ready for $os/$arch: $(du -sh release | cut -f1)"
