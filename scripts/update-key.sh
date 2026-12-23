#!/bin/sh
# Makes the key updates are signed with, once (`make update-key`), and says
# what to write into the source so that Condu knows it.
#
# Why: Condu installs an update only if its feed is signed with the makers'
# key (docs/adr/0009). The public half is in the program; the private half
# stays here, on the Mac releases are made on, and `make package` signs with it.
#
# What it does: makes an ECDSA P-256 key and puts it into your login keychain
# as the password "Condu Update Key". It needs no administrator and sends
# nothing anywhere; the private half is never printed, written to a file or
# put into this repository. A key that is there already is left as it is, and
# only its public half is said again.
#
# Keep it to yourself, and keep a copy of the keychain: whoever has the key can
# sign an update every Condu takes, and without it no installed Condu can be
# updated any more. macOS lets its own `security` tool read it without asking,
# so any program that runs as you can: that is the price of packaging without
# a question each time.
#
# CONDU_KEYCHAIN=<file> uses that keychain instead of yours: for the tests.
set -eu
NAME="Condu Update Key"
RING="${CONDU_KEYCHAIN:-$(security login-keychain | sed 's/^ *"\(.*\)"$/\1/')}"

if security find-generic-password -s "$NAME" "$RING" >/dev/null 2>&1; then
  echo "update-key: \"$NAME\" is there already and stays as it is"
else
  # macOS' own openssl. The key goes through pipes only: no file, and no argument, which every program could read.
  KEY="$(/usr/bin/openssl ecparam -name prime256v1 -genkey -noout | /usr/bin/openssl base64 -A)"
  [ -n "$KEY" ] || { echo "update-key: openssl made no key" >&2; exit 1; }
  printf 'add-generic-password -a condu -s "%s" -w %s "%s"\n' "$NAME" "$KEY" "$RING" | security -i ||
    { echo "update-key: the keychain didn't take the key" >&2; exit 1; }
  echo "update-key: made \"$NAME\" in $RING"
fi

PUBLIC="$(security find-generic-password -s "$NAME" -w "$RING" | /usr/bin/openssl base64 -d -A |
  /usr/bin/openssl ec -pubout -outform DER 2>/dev/null | /usr/bin/openssl base64 -A)"
[ -n "$PUBLIC" ] || { echo "update-key: the key can't be read from $RING" >&2; exit 1; }
echo "Write its public half into Sources/ConduKit/System/Updater.swift, in place of the line that is there:"
echo "    public static let key = \"$PUBLIC\""
