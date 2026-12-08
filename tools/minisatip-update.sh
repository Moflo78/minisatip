#!/bin/sh
# Installs a minisatip ARM release of the fork on an enigma2 box.
# Usage: minisatip-update [TAG|latest]   or   minisatip-update --rollback
set -e

REPO=${REPO:-Moflo78/minisatip}
BIN=${BIN:-/usr/bin/minisatip}
INIT=${INIT:-/etc/init.d/minisatip}
TMP=/tmp/minisatip-update.$$

die() {
    echo "minisatip-update: $*" >&2
    rm -rf "$TMP"
    exit 1
}

fetch() { # url file
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL -o "$2" "$1"
    else
        wget -q -O "$2" "$1"
    fi
}

stop_minisatip() {
    if [ -x "$INIT" ]; then "$INIT" stop >/dev/null 2>&1 || true; fi
    killall minisatip 2>/dev/null || true
    sleep 1
}

start_minisatip() {
    [ -x "$INIT" ] || die "$INIT missing, start minisatip by hand"
    "$INIT" start >/dev/null 2>&1 || true
    sleep 2
    pidof minisatip >/dev/null ||
        die "minisatip did not start, undo with: $0 --rollback"
    echo "running: $("$BIN" -h 2>/dev/null | head -1)"
}

if [ "$1" = "--rollback" ]; then
    [ -f "$BIN.prev" ] || die "no $BIN.prev to roll back to"
    stop_minisatip
    # swap, so a second --rollback returns to the newer binary
    mv "$BIN" "$BIN.swap" && mv "$BIN.prev" "$BIN" && mv "$BIN.swap" "$BIN.prev"
    start_minisatip
    exit 0
fi

TAG=${1:-latest}
if [ "$TAG" = "latest" ]; then
    URL="https://github.com/$REPO/releases/latest/download"
else
    URL="https://github.com/$REPO/releases/download/$TAG"
fi

mkdir -p "$TMP"
echo "downloading $TAG from $REPO ..."
fetch "$URL/minisatip-arm" "$TMP/minisatip" || die "download failed: $URL/minisatip-arm"
fetch "$URL/sha256sums.txt" "$TMP/sha256sums.txt" || die "download failed: sha256sums.txt"

want=$(awk '$2 == "minisatip-arm" { print $1 }' "$TMP/sha256sums.txt")
got=$(sha256sum "$TMP/minisatip" | cut -d' ' -f1)
[ -n "$want" ] && [ "$want" = "$got" ] || die "checksum mismatch, nothing changed"
[ "$(dd if="$TMP/minisatip" bs=1 skip=1 count=3 2>/dev/null)" = "ELF" ] ||
    die "not an ELF binary, nothing changed"
chmod 755 "$TMP/minisatip"
"$TMP/minisatip" -h 2>/dev/null | grep -q "version" ||
    die "the new binary does not run on this box, nothing changed"

stop_minisatip
[ -f "$BIN" ] && cp -p "$BIN" "$BIN.prev"
cp "$TMP/minisatip" "$BIN"
chmod 755 "$BIN"
rm -rf "$TMP"
start_minisatip
echo "previous binary kept as $BIN.prev (undo: $0 --rollback)"
