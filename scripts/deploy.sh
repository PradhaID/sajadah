#!/bin/sh
# Runs on the server, inside a clone of this repository. Pulls the code, downloads the matching
# GitHub release, checks it, switches to it, and rolls back if the new version does not answer.
# Usage: scripts/deploy.sh [vX.Y.Z]   (default: the newest release)
# Settings: SAJADAH_ADDR (default 127.0.0.1:3022), SAJADAH_NAME (pm2 name, default sajadah)
set -eu
cd "$(dirname "$0")/.."
repo=PradhaID/sajadah
addr=${SAJADAH_ADDR:-127.0.0.1:3022}
name=${SAJADAH_NAME:-sajadah}
git pull --ff-only --quiet
tag=${1:-$(curl -fsSL "https://api.github.com/repos/$repo/releases/latest" | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p')}
test -n "$tag" || { echo "no release found" >&2; exit 1; }
dir=releases/$tag
case $(uname -m) in
	x86_64) arch=amd64 ;;
	aarch64) arch=arm64 ;;
	*) echo "no release for $(uname -m)" >&2; exit 1 ;;
esac
if [ ! -x "$dir/quran-server" ]; then
	tmp=$(mktemp -d)
	trap 'rm -rf "$tmp"' EXIT
	base=https://github.com/$repo/releases/download/$tag/sajadah-linux-$arch.tar.gz
	curl -fsSL -o "$tmp/r.tar.gz" "$base"
	curl -fsSL -o "$tmp/r.sha256" "$base.sha256"
	[ "$(sha256sum "$tmp/r.tar.gz" | cut -d' ' -f1)" = "$(cut -d' ' -f1 "$tmp/r.sha256")" ] || { echo "download does not match its checksum" >&2; exit 1; }
	mkdir -p "$tmp/x" && tar -C "$tmp/x" -xzf "$tmp/r.tar.gz" 2>/dev/null
	(cd "$tmp/x" && sha256sum --quiet -c SHA256SUMS)
	mkdir -p releases && mv "$tmp/x" "$dir"
fi
previous=$(readlink current 2>/dev/null || true)
ln -sfn "$dir" current
# A systemd user service called sajadah (docs/LAUNCH.md) wins; it has its own address in the unit file.
XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}
export XDG_RUNTIME_DIR
start() {
	if systemctl --user is-enabled "$name" >/dev/null 2>&1; then
		systemctl --user restart "$name"
	elif command -v pm2 >/dev/null; then
		pm2 describe "$name" >/dev/null 2>&1 && pm2 delete "$name" >/dev/null
		pm2 start "$PWD/current/quran-server" --name "$name" --cwd "$PWD" -- -addr "$addr" -content "$PWD/current/content" >/dev/null
		pm2 save >/dev/null
	else
		[ -f server.pid ] && kill "$(cat server.pid)" 2>/dev/null && sleep 1
		nohup "$PWD/current/quran-server" -addr "$addr" -content "$PWD/current/content" >>server.log 2>&1 &
		echo $! >server.pid
	fi
}
start
for _ in 1 2 3 4 5 6 7 8 9 10; do
	sleep 1
	got=$(curl -fsS "http://$addr/healthz" 2>/dev/null || true)
	[ -n "$got" ] && break
done
if [ -z "$got" ]; then
	echo "$tag did not answer on $addr" >&2
	if [ -n "$previous" ]; then ln -sfn "$previous" current && start && echo "rolled back to $previous" >&2; fi
	exit 1
fi
echo "$tag running on $addr, content $got"
ls -1d releases/* | sort -V | head -n -3 | xargs -r rm -rf   # keep the newest three
