# Contributing to Condu

Thank you for wanting to help. Bug reports, ideas, translations and code are
all welcome.

## Before you start

- **Found a bug?** Open an issue in the repository: what you did, what
  happened, the Condu version, the macOS version and the Mac model. Condu has
  been used on macOS 26 and 27, and by one user on 14; reports from other models and from
  older macOS versions are especially valuable.
- **Thinking of a big change?** Open an issue and talk the idea through before
  writing the code. Condu wants to stay small and light; features that would
  break with every macOS update are not taken.
- **Found a security hole?** Do not open an issue; see [SECURITY.md](SECURITY.md).

## Rules that cannot change

A change that breaks one of the
[rules that are not up for negotiation](CLAUDE.md#rules-that-are-not-up-for-negotiation)
is not taken, however useful it is. They are about the app's size, public macOS
APIs only, never touching the system's files or the Dock, and running on every
Apple Silicon Mac, from macOS 12 on. Read them before you start. The reasons are in
[docs/adr/](docs/adr) (in Turkish).

## Setup

An Apple Silicon Mac and Apple's Command Line Tools are enough
(`xcode-select --install`). Xcode is needed only to make a
[release](#releases).

`make help` lists the main commands; `make app` builds `build/Condu.app` and
`make all` builds it and runs every test and check. Do not run the tests with
`swift test` directly. `make e2e` drives a copy of the app with a data folder of its
own and stand-ins for your Mac and the internet: it touches nothing of yours, but
the island flickers at the top of your screen while it runs.

Each check of `make gates` also runs alone: `make size` and `make compat` look
at the built app, `make forbidden` at the source and the built app, `make docs`
at the documents and `make lang` at the language files. `make clean` removes
`.build`, `build` and `dist`.

[CLAUDE.md](CLAUDE.md) is written for people as well as for coding agents: the
commands, how the code is put together, and which document holds what. How to
write a tab, a setting or a test is under [.claude/rules/](.claude/rules); the
design in detail is in [docs/TEKNIK-TASARIM.md](docs/TEKNIK-TASARIM.md) (in
Turkish).

## When a change is done

- [ ] It holds one fix or one feature.
- [ ] The logic is in pure functions in `ConduCore`, with a unit test.
- [ ] If it changes how Condu looks, it was drawn in `design/` and agreed on first.
- [ ] If it touches the interface, it has a drawing test: at the usual and the
      narrow width, with long values; nothing overflows. The `make shots`
      pictures were looked at. If a picture the README or the guide shows changed,
      `make pictures` was run.
- [ ] If it touches behaviour, it has an end-to-end scenario.
- [ ] `make all` is green.
- [ ] Every API newer than macOS 12 is guarded with `#available`, and older
      versions have a behaviour of their own.
- [ ] Every text the user sees is inside `tr("…")` and has its line in all
      eleven language files.
- [ ] A new setting is in `Config.swift` and `SettingsModel.swift`.
- [ ] If something new goes online, is kept, or is read from outside Condu's
      own folder, it is in [PRIVACY.md](docs/PRIVACY.md) and in the short tables
      of [docs/GUIDE.md](docs/GUIDE.md).
- [ ] If the app can change something new outside its own folder, or a feature
      needs a permission, it is in [SECURITY.md](SECURITY.md).
- [ ] [docs/GUIDE.md](docs/GUIDE.md) and [docs/STATUS.md](docs/STATUS.md) describe
      as working only what really works; `CHANGELOG.md` is up to date.
- [ ] No document says the same thing twice, and none was left saying what is no
      longer true
      ([every fact has one home](CLAUDE.md#every-fact-has-one-home)).
- [ ] No one's real data is in the tests, the pictures or the logs. A test
      that needs the clipboard uses one of its own (`CONDU_PASTEBOARD`), never
      the user's, and never the user's Keychain.

## Style

The details are in [docs/STIL-REHBERI.md](docs/STIL-REHBERI.md) (in Turkish).
In short:

- Keep to the style of the code around you. Every file in
  `Sources/` starts with a short comment that says what it is for and why.
  Comments are short, plain English and say *why*.
- Test names are sentences that describe the behaviour.
- Colours come from the theme; the style guide names the few places for a fixed
  one. Symbols are SF Symbols and are given with a fallback name for older macOS.

## Commit messages

Messages follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/),
in English:

```text
fix(search): open apps as apps, not as files

macOS wants to pass on the right to write into a file it opens, refuses that for
an app, and tells the user so.
```

- **First line:** `type(scope): what the commit does`. In the imperative ("add",
  not "added"), small first letter, no full stop, at most 72 characters.
- **Type:**

  | Type | For |
  |---|---|
  | `feat` | something new the user can do or see |
  | `fix` | something that went wrong and no longer does |
  | `perf` | the same, with less memory, processor or disk |
  | `refactor` | the code changes, what it does stays |
  | `test` | only tests |
  | `docs` | only documents |
  | `build` | the Makefile, the scripts, signing, packaging |
  | `chore` | what fits nowhere else |

- **Scope,** if there is one area: a tab by its name in `config.toml` (`music`,
  `tools`, `search`…), or `island`, `popups`, `settings`, `i18n`, `net`, `seal`,
  `gate` (`FileGate`). Leave it out when the change is about the whole app.
- **Body,** after a blank line: why, and what the user will notice. Lines of
  about 72 characters. Not needed when the first line says it all.
- **A change that breaks something the user has** (a setting's name, a file in
  the data folder) has a `!` after the type and a `BREAKING CHANGE:` line at the
  end.
- One commit does one thing. The documents go into the same commit as the code
  they describe.

## Branches

- **`main` can be released at any time.** What is in it is finished: its tests
  pass, its documents say what is so.
- **Work happens on a short branch** made from `main` and named after its commit
  type: `feat/…`, `fix/…`, `docs/…`. It goes into `main` through a pull request,
  or, for the makers, as a fast-forward once it was tried by hand. Then it is
  deleted.
- **There is no `develop`.** Until a release something may simply wait on its
  branch.
- **`release/0.1`** exists only when a version that is out needs a fix while
  `main` holds work that can't go out yet. It starts at that version's tag; the
  fix is made in `main` first and picked over.

GitHub runs the build, the gates and `make test` for every pull request and
for what reaches `main` or a `release/…` branch (`.github/workflows/test.yml`),
unless only documents and their pictures changed: run `make docs` for those.
`make e2e` is run by hand.

## Releases

**The number** stands in one place, `Sources/ConduCore/Version.swift`, and
follows [Semantic Versioning](https://semver.org/). What the commits since the
last release are decides it:

| Since the last release | Before 1.0 | From 1.0 on |
|---|---|---|
| only `fix`, `perf` and what the user doesn't notice | 0.1.0 → 0.1.1 | 1.0.0 → 1.0.1 |
| a `feat` | 0.1.0 → 0.2.0 | 1.0.0 → 1.1.0 |
| a `!` (something the user has breaks) | 0.1.0 → 0.2.0 | 1.0.0 → 2.0.0 |

1.0.0 comes when the settings and the files in the data folder are meant to
stay as they are. Numbers only, no `-beta`: the updater takes nothing else. One
that is still to be tried is marked as a pre-release on GitHub instead.

**Making one** (for the makers; the reasons are in
[ADR 0010](docs/adr/0010-dagitim.md), in Turkish):

1. On a branch: the number in `Version.swift`, and in `CHANGELOG.md`
   `## [Unreleased]` becomes `## [0.1.0] - 2027-01-31`, with an empty
   `## [Unreleased]` above it. If it has something to tell, its few lines go into
   `News.swift` with the number, and into the language files: installed Condus show
   them once after the update, and, before it, the first three (`scripts/update-news.py` puts them
   into the updates' file): what matters most comes first. `make pictures` too: the guide shows
   the number and these lines in Settings. Its commit is `chore: release 0.1.0`.
2. Merge it into `main` and push.
3. `make release`. It checks what is needed, runs every test, has Apple check the
   packages and leaves a draft on GitHub, marked as a pre-release.
4. Look at the draft and press **Publish**. That makes the tag `v0.1.0`, which is
   never moved: a mistake is mended with the next number.
5. Download it with a browser, on a Mac that never had this build, and try it.
6. `gh release edit v0.1.0 --prerelease=false --latest`. From now on installed
   Condus are offered it.
7. Correct what the release made untrue: the version and its date in
   `docs/STATUS.md`, the version at the top of `docs/PRIVACY.md`, and `docs/ROADMAP.md`.
   The README's download button leads to the latest release by itself, because the
   `.dmg` is called `Condu.dmg` in every one.

Needed once, before the first:

- A "Developer ID Application" certificate in the keychain.
- Xcode, for Apple's check, and the notary's password in the keychain
  (`scripts/package.sh` says how).
- GitHub's `gh`, signed in (`gh auth login`).
- The key updates are signed with: `make update-key` makes it and prints the
  line with its public half, which goes into
  `Sources/ConduKit/System/Updater.swift`.
- The address of the updates' file, as the default of `UpdateConfig.feed` in
  `Sources/ConduCore/Config.swift`. No script checks that it leads to this
  repository's releases, and with a wrong one an installed Condu never hears of
  a new version.

## Translations

The words Condu shows are under `Resources/lang`, one file per language. Each
line is the English text, a tab character and the translation.

- To fix a translation, change the text after the tab.
- When you add or change English text in the code, its line is added or changed
  in all eleven files; when a text goes, its lines go. `make gates` stops at a
  text without its line, at a line no text uses, at a translation that lost or
  repeats a `{}`, and at one still in English where the language has other
  letters (a name that stays goes into `STAYS` in `scripts/check-lang.py`). For a
  language you do not speak, write the best line you can and say so in the pull
  request.
- Keep the `{}` placeholders; you may move them within the sentence, or write
  `{0}`, `{1}` to change their order.
- Keep it short: the island is small, and `make test` draws every tab in every
  language and fails when a text is cut. If yours is, say the same in fewer
  words. `CONDU_LANG=de make shots` puts the pictures of one language into
  `build/shots/de`.
- A page or permission of macOS has the name macOS itself gives it in that
  language.
- Product names (Condu, macOS, Spotify…) are not translated.

What was written for Condu in the ten languages besides Turkish has not been read
by native speakers yet: corrections are very welcome. Some of the lines come from another
project ([THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md)).
