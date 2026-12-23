#!/bin/sh
# Prints the feed's file for a package: what `[update] feed` leads to, signed
# with the key `make update-key` made. Used by scripts/package.sh.
#
#   sh scripts/sign-update.sh <package.zip> <version> <https address of the package>
#
# What is signed is `UpdateFeed.signed` (Sources/ConduCore/Update.swift), said
# here once more in sh; a test holds the two together (UpdaterTests).
# CONDU_KEYCHAIN=<file> takes the key from that keychain: for the tests.
set -eu
ZIP="$1" VERSION="$2" URL="$3"
NAME="Condu Update Key"

SIZE="$(stat -f %z "$ZIP")"
HASH="$(/usr/bin/openssl dgst -sha256 -r "$ZIP" | cut -c1-64)"
SAID="$(mktemp "${TMPDIR:-/tmp}/condu-feed.XXXXXX")"
trap 'rm -f "$SAID"' EXIT INT TERM HUP
printf 'dev.condu.mac\n%s\n%s\n%s\n' "$VERSION" "$SIZE" "$HASH" > "$SAID"
# The key goes from the keychain to openssl through a pipe, never through a file or an argument.
SIGNATURE="$(security find-generic-password -s "$NAME" -w ${CONDU_KEYCHAIN:+"$CONDU_KEYCHAIN"} | /usr/bin/openssl base64 -d -A |
  /usr/bin/openssl dgst -sha256 -sign /dev/stdin "$SAID" | /usr/bin/openssl base64 -A)"
[ -n "$SIGNATURE" ] || { echo "sign-update: \"$NAME\" couldn't sign" >&2; exit 1; }
printf '{"version": "%s", "url": "%s", "size": %s, "sha256": "%s", "signature": "%s"}\n' "$VERSION" "$URL" "$SIZE" "$HASH" "$SIGNATURE"
