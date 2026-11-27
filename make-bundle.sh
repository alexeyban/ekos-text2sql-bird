#!/usr/bin/env bash
# Build the offline bundle: this repository as committed, plus the EKOS archive in vendor/, as one
# zip. With it, ./install-ekos.sh downloads nothing.
#
#   ./make-bundle.sh        ->  dist/ekos-bird-submission-1.3.0.zip
set -euo pipefail
VERSION=1.3.0
NAME="ekos-${VERSION}-x86_64-unknown-linux-musl"
SHA256=c0358a8187cac55ec0c7af4ae3e5e6fd617614f9ba2ba310184a20eacbbc86b9
HERE=$(cd "$(dirname "$0")" && pwd)
OUT="$HERE/dist"
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
TOP="$STAGE/ekos-bird-submission-${VERSION}"

mkdir -p "$TOP/vendor" "$OUT"
git -C "$HERE" archive HEAD | tar -x -C "$TOP"
curl -fsSL -o "$TOP/vendor/${NAME}.tar.gz" \
  "https://github.com/alexeyban/EKOS/releases/download/v${VERSION}/${NAME}.tar.gz"
echo "${SHA256}  $TOP/vendor/${NAME}.tar.gz" | sha256sum -c - >/dev/null
(cd "$TOP" && find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS)
rm -f "$OUT/ekos-bird-submission-${VERSION}.zip"
(cd "$STAGE" && zip -qr "$OUT/ekos-bird-submission-${VERSION}.zip" "ekos-bird-submission-${VERSION}")
(cd "$OUT" && sha256sum "ekos-bird-submission-${VERSION}.zip")
