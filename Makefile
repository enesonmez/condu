# Condu: the commands everybody needs. `make help` lists them.
.PHONY: design pictures help build app signing test shots e2e gates size compat forbidden docs lang measure package update-key release clean all

help:
	@echo "make build      debug build"
	@echo "make app        build/Condu.app (release, signed)"
	@echo "make signing    once: a certificate of your own, so macOS keeps Condu's permissions"
	@echo "make test       unit and drawing tests"
	@echo "make shots      draws every tab into build/shots"
	@echo "make pictures   shots, then the README's pictures into docs/pictures"
	@echo "make design     draws the look of every tab, before it is coded, into build/design"
	@echo "make e2e        starts the built app and drives it end to end"
	@echo "make gates      size, compatibility, forbidden-API, document and language checks"
	@echo "make measure    memory and processor use, closed and open"
	@echo "make package    dist/Condu-<version>.zip, Condu.dmg and the signed feed for updates"
	@echo "make update-key once: the key updates are signed with"
	@echo "make release    every test, the packages, and a draft on GitHub"
	@echo "make all        app, test, e2e, gates"

build:
	swift build

app:
	sh scripts/build-app.sh

signing:
	sh scripts/signing.sh

# One test at a time: the drawing tests use AppKit, which is not made for several threads at once.
test:
	sh scripts/test.sh --no-parallel --filter 'ConduCoreTests|ConduKitTests'

shots:
	rm -rf build/shots
	CONDU_SHOTS=$(CURDIR)/build/shots sh scripts/test.sh --no-parallel --filter 'ConduKitTests'

# The look of every tab as it is agreed on before it is coded (design/).
design:
	python3 -B design/build.py

# The README's pictures, from the drawing tests.
pictures: shots
	sh scripts/pictures.sh

e2e: app
	sh scripts/e2e.sh

size:
	sh scripts/check-size.sh

compat:
	sh scripts/check-compat.sh

forbidden:
	sh scripts/check-forbidden.sh

# The documents: links, numbers in their place, CLAUDE.md short.
docs:
	python3 scripts/check-docs.py

# The language files: every text the code shows is in all of them.
lang:
	python3 scripts/check-lang.py

gates: size compat forbidden docs lang

measure:
	sh scripts/measure.sh

package:
	sh scripts/package.sh

update-key:
	sh scripts/update-key.sh

release:
	sh scripts/release.sh

all: app test e2e gates

clean:
	rm -rf .build build dist
