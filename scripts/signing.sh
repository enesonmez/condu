#!/bin/sh
# Makes a certificate of your own to sign Condu with, once (`make signing`).
#
# Why: without one every build is signed "ad hoc", and macOS takes each for
# another app. A permission given to the last build (Screen Recording,
# Accessibility, Bluetooth…) is then refused to the next, however often its
# switch is turned off and on. Signed with the same certificate they are one
# app to macOS, and the permission stays.
#
# What it does: makes a key and a certificate that is good for signing
# programs only, and puts both into your login keychain. It costs nothing,
# needs no Apple account and no administrator, sends nothing anywhere and
# changes no trust settings: to other Macs the app is as unknown as before.
# (A followed calendar's key still has to be unlocked after a build: the
# Keychain goes by an Apple team, which such a certificate doesn't have.)
#
# Keep the key to yourself: whoever has it can sign a program that gets
# Condu's permissions on your Mac. It is never part of this repository.
set -eu
NAME="Condu Local Signing"

if security find-identity -p codesigning | grep -qF "\"$NAME\""; then
  echo "signing: \"$NAME\" is there already; nothing to do"
  exit 0
fi

# The key is on the disk only for a moment, where nobody else may read it.
umask 077
WORK="$(mktemp -d "${TMPDIR:-/tmp}/condu-signing.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT INT TERM HUP
PASS="$(/usr/bin/openssl rand -hex 24)"
cat > "$WORK/about" <<CERT
[req]
distinguished_name = name
x509_extensions = use
prompt = no
[name]
CN = $NAME
[use]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CERT
# macOS' own openssl: another one on the PATH may write a file the Keychain can't read.
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 7300 -config "$WORK/about" \
  -keyout "$WORK/key" -out "$WORK/cert" 2>/dev/null
CONDU_PASS="$PASS" /usr/bin/openssl pkcs12 -export -inkey "$WORK/key" -in "$WORK/cert" -name "$NAME" \
  -out "$WORK/both.p12" -passout env:CONDU_PASS
# Only codesign may use the key without being named by you.
security import "$WORK/both.p12" -P "$PASS" -T /usr/bin/codesign >/dev/null

security find-identity -p codesigning | grep -qF "\"$NAME\"" || { echo "signing: the certificate didn't arrive in the keychain" >&2; exit 1; }
echo "signing: made \"$NAME\" in your login keychain."
echo "Now run 'make app'. The first time macOS asks whether codesign may use the key:"
echo "type your Mac's password and choose \"Always Allow\"."
