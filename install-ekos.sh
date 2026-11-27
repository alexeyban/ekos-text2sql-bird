#!/usr/bin/env bash
# The EKOS installer for this BIRD run. It is not EKOS's general installer.
#
#   ./install-ekos.sh
#
# What it does: puts one file, the `ekos` program, into ./ekos-bin/ of this directory.
#   - the exact release the dev result was produced with (EKOS 1.3.0, a static Linux build);
#   - checked against the SHA-256 written in this script before it is unpacked;
#   - taken from ./vendor/ when the archive is there (the offline bundle), else downloaded from
#     the public GitHub release.
# What it does not do: no sudo, no change to PATH or to any shell file, no service, no web
# console, no setup wizard, nothing outside this directory. To remove it: rm -rf ekos-bin.
set -euo pipefail

VERSION=1.3.0
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64)
    TARGET=x86_64-unknown-linux-musl
    SHA256=c0358a8187cac55ec0c7af4ae3e5e6fd617614f9ba2ba310184a20eacbbc86b9 ;;
  *)
    echo "This installer has the Linux x86_64 build only (found $(uname -s) $(uname -m))." >&2
    echo "Use the Docker image instead: see README.md." >&2
    exit 2 ;;
esac

HERE=$(cd "$(dirname "$0")" && pwd)
NAME="ekos-${VERSION}-${TARGET}"
ARCHIVE="$HERE/vendor/${NAME}.tar.gz"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

if [ -f "$ARCHIVE" ]; then
  echo "using the bundled archive: vendor/${NAME}.tar.gz"
  cp "$ARCHIVE" "$TMP/ekos.tar.gz"
else
  URL="https://github.com/alexeyban/EKOS/releases/download/v${VERSION}/${NAME}.tar.gz"
  echo "downloading $URL"
  curl -fsSL -o "$TMP/ekos.tar.gz" "$URL"
fi

echo "${SHA256}  $TMP/ekos.tar.gz" | sha256sum -c - >/dev/null \
  || { echo "checksum mismatch: the archive is not EKOS ${VERSION}; nothing was installed" >&2; exit 1; }
echo "checksum ok: ${SHA256}"

tar -xzf "$TMP/ekos.tar.gz" -C "$TMP"
mkdir -p "$HERE/ekos-bin"
install -m 0755 "$TMP/${NAME}/ekos" "$HERE/ekos-bin/ekos"
echo "installed: $HERE/ekos-bin/ekos ($("$HERE/ekos-bin/ekos" --version))"
echo "run.sh finds it there; nothing else to set up."
