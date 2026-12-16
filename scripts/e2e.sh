#!/bin/sh
# End-to-end tests: starts the built app (build/Condu.app, or $CONDU_APP) with
# a data folder of its own and drives it. Build the app first: `make app`.
set -eu
cd "$(dirname "$0")/.."
APP="${CONDU_APP:-$PWD/build/Condu.app}"
if [ ! -x "$APP/Contents/MacOS/Condu" ]; then
  echo "e2e: no app at $APP (run: make app)" >&2
  exit 1
fi
export CONDU_APP="$APP"
# One app at a time: they would all sit in the same place on the screen.
exec sh scripts/test.sh --no-parallel --filter 'E2ETests' "$@"
