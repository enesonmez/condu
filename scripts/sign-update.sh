#!/bin/sh
# Prints the feed's file for a package: what `[update] feed` leads to, signed
# with the key `make update-key` made. Used by scripts/package.sh.
#
#   sh scripts/sign-update.sh <package.zip> <version> <https address of the package> [what it brings]
#
# The last is what scripts/update-news.py prints. What is signed is
# `UpdateFeed.signed` and `signedNews` (Sources/ConduCore/Update.swift), said
# here once more in sh; a test holds the two together (UpdaterTests).
# CONDU_KEYCHAIN=<file> takes the key from that keychain: for the tests.
set -eu
ZIP="$1" VERSION="$2" URL="$3" NEWS="${4:-}"
NAME="Condu Update Key"

SIZE="$(stat -f %z "$ZIP")"
HASH="$(/usr/bin/openssl dgst -sha256 -r "$ZIP" | cut -c1-64)"
SAID="$(mktemp "${TMPDIR:-/tmp}/condu-feed.XXXXXX")"
trap 'rm -f "$SAID"' EXIT INT TERM HUP
# Signs what is in $SAID. The key goes from the keychain to openssl through a pipe, never through a file or an argument.
sign() {
  MADE="$(security find-generic-password -s "$NAME" -w ${CONDU_KEYCHAIN:+"$CONDU_KEYCHAIN"} | /usr/bin/openssl base64 -d -A |
    /usr/bin/openssl dgst -sha256 -sign /dev/stdin "$SAID" | /usr/bin/openssl base64 -A)"
  [ -n "$MADE" ] || { echo "sign-update: \"$NAME\" couldn't sign" >&2; exit 1; }
}
printf 'dev.condu.mac\n%s\n%s\n%s\n' "$VERSION" "$SIZE" "$HASH" > "$SAID"
sign
SIGNATURE="$MADE" MORE=""
if [ -n "$NEWS" ]; then
  # Signed apart: a Condu from before 0.4.0 knows nothing of these lines and takes the feed all the same.
  printf 'dev.condu.mac\n%s\nnews\n%s' "$VERSION" "$NEWS" > "$SAID"
  sign
  MORE=", \"news\": $(python3 -c 'import json, sys; print(json.dumps(sys.argv[1], ensure_ascii=False))' "$NEWS"), \"newsSignature\": \"$MADE\""
fi
printf '{"version": "%s", "url": "%s", "size": %s, "sha256": "%s", "signature": "%s"%s}\n' "$VERSION" "$URL" "$SIZE" "$HASH" "$SIGNATURE" "$MORE"
