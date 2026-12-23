#!/bin/sh
# Puts a release on GitHub as a draft (`make release`). How a version gets its
# number, and what to do before and after, is in CONTRIBUTING.md, "Releases".
#
# It looks first and builds afterwards: what is missing is said before
# anything takes time. Then every test, the packages (scripts/package.sh) and
# the draft. A draft is seen by nobody but the makers, and its tag is made
# only when a person presses Publish: that press stays theirs. It is marked as
# a pre-release, which GitHub's "latest" address passes over: no installed
# Condu is offered it until the mark is taken off.
set -eu
cd "$(dirname "$0")/.."
no() { echo "release: $1" >&2; exit 1; }

VERSION="$(sed -n 's/^public let conduVersion = "\(.*\)"$/\1/p' Sources/ConduCore/Version.swift)"
TAG="v$VERSION"
BRANCH="$(git branch --show-current)"
case "$BRANCH" in main | release/*) ;; *) no "releases are made on main or release/…, this is \"$BRANCH\"" ;; esac
[ -z "$(git status --porcelain)" ] || no "there are changes that are not committed"
git fetch -q --tags origin
[ "$(git rev-parse HEAD)" = "$(git rev-parse -q --verify "origin/$BRANCH")" ] || no "$BRANCH here and on GitHub are not the same"
! git rev-parse -q --verify "refs/tags/$TAG" >/dev/null || no "$TAG is out already: raise the number in Sources/ConduCore/Version.swift"

# What GitHub shows: this version's part of the changelog.
mkdir -p build
NOTES=build/release-notes.md
awk -v head="## [$VERSION]" 'index($0, "## [") == 1 { on = index($0, head) == 1; next } on' CHANGELOG.md > "$NOTES"
grep -q '[^[:space:]]' "$NOTES" || no "CHANGELOG.md has nothing under \"## [$VERSION]\""

! grep -q 'public static let key = ""' Sources/ConduKit/System/Updater.swift ||
  no "Updater.key is empty: make update-key, and write what it says into Updater.swift"
security find-identity -v -p codesigning | grep -q '"Developer ID Application: ' || no "no \"Developer ID Application\" certificate in the keychain"
REPO="$(gh repo view --json nameWithOwner --jq .nameWithOwner)" || no "gh doesn't reach the repository (gh auth login)"
! gh release view "$TAG" >/dev/null 2>&1 || no "GitHub has a draft or release $TAG already"

make all
make package CONDU_PACKAGE_URL="https://github.com/$REPO/releases/download/$TAG/Condu-$VERSION.zip"
# Without a feed no installed Condu would ever hear of this version.
[ -f dist/update.json ] || no "make package made no feed"

gh release create "$TAG" --draft --prerelease --target "$(git rev-parse HEAD)" --title "Condu $VERSION" --notes-file "$NOTES" \
  "dist/Condu-$VERSION.dmg" "dist/Condu-$VERSION.zip" dist/update.json
echo "release: the draft is on GitHub. Look at it, press Publish, download it with a browser and try it; then:"
echo "  gh release edit $TAG --prerelease=false --latest"
