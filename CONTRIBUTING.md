# Contributing to Condu

Thank you for wanting to help. Bug reports, ideas, translations and code are
all welcome.

## Before you start

- **Found a bug?** Open an issue in the repository: what you did, what
  happened, the Condu version, the macOS version and the Mac model. Condu has
  only been run on a single machine so far; reports from other models and from
  older macOS versions are especially valuable.
- **Thinking of a big change?** Open an issue and talk the idea through before
  writing the code. Condu wants to stay small and light; features that would
  break with every macOS update are not taken.
- **Found a security hole?** Do not open an issue; see [SECURITY.md](SECURITY.md).
- Condu is an adaptation. Do not report the source project's problems to Condu,
  or Condu's problems to the source project.

## Rules that cannot change

A change that breaks one of these is not taken, however useful it is:

1. The built app is at most 10 MB.
2. Public macOS APIs only.
3. No administrator rights; nothing is written to system files or to other
   apps' settings. Every file write goes through `FileGate`.
4. No feature that touches the Dock.
5. The deployment target is macOS 11.0, arm64 only; no `async/await`, no
   SwiftUI and no third-party dependencies.

The reasons are in [docs/adr/](docs/adr) (in Turkish).

## Setup

An Apple Silicon Mac and Apple's Command Line Tools are enough
(`xcode-select --install`). Xcode is not needed.

```sh
make app      # build/Condu.app
make test     # unit + drawing tests
make shots    # draws the pictures into build/shots
make pictures # shots, then copies the README's pictures into docs/pictures
make e2e      # starts the app and drives it end to end
make gates    # size, compatibility, forbidden APIs
make all      # all of the above
```

Do not run the tests with `swift test` directly; with the Command Line Tools
the path to Swift Testing has to be given by hand, and `make` does that. How
the code is put together is in [CLAUDE.md](CLAUDE.md); the design in detail is
in [docs/TEKNIK-TASARIM.md](docs/TEKNIK-TASARIM.md) (in Turkish).

## When a change is done

- [ ] It holds one fix or one feature.
- [ ] The logic is in pure functions in `ConduCore`, with a unit test.
- [ ] If it touches the interface, it has a drawing test: at the usual and the
      narrow width, with long values; nothing overflows. The `make shots`
      pictures were looked at. If a picture the README shows changed,
      `make pictures` was run.
- [ ] If it touches behaviour, it has an end-to-end scenario.
- [ ] `make all` is green.
- [ ] Every API newer than macOS 11 is guarded with `#available`, and older
      versions have a behaviour of their own.
- [ ] Every text the user sees is inside `tr("…")` and was added to the
      language files.
- [ ] A new setting is in `Config.swift` and `SettingsModel.swift`.
- [ ] If something new goes online, a row was added to the "What goes online"
      table in the README and to [PRIVACY.md](PRIVACY.md).
- [ ] If something new is kept, or read from outside Condu's own folder, it
      is in the README's "Your data" table, in [PRIVACY.md](PRIVACY.md) and
      in [SECURITY.md](SECURITY.md).
- [ ] The README describes as working only what really works; `CHANGELOG.md`
      is up to date.
- [ ] No one's real data is in the tests, the pictures or the logs. A test
      that needs the clipboard uses one of its own (`CONDU_PASTEBOARD`), never
      the user's, and never the user's Keychain.

## Style

The details are in [docs/STIL-REHBERI.md](docs/STIL-REHBERI.md) (in Turkish).
In short:

- Keep to the style of the code around you. Every file starts with a short
  header comment that says what it is for and why. Comments are short, plain
  English and say *why*.
- Test names are sentences that describe the behaviour.
- Colours come from the theme; do not write fixed colours. Symbols are SF
  Symbols and are given with a fallback name for older macOS.
- Commit messages are in English and in the imperative: `Add the notes tab`.
- The README and the pages at the top of the repository are in English; the
  internal design notes under `docs/` are in Turkish. [CLAUDE.md](CLAUDE.md)
  lists which is which.

## Translations

The words Condu shows are under `Resources/lang`, one file per language. Each
line is the English text, a tab character and the translation.

- To fix a translation, change the text after the tab.
- When you add or change English text in the code, add a line to every
  language file. Do not add the line for a language you cannot translate into;
  the text then shows in English there.
- Keep the `{}` placeholders; you may move them within the sentence, or write
  `{0}`, `{1}` to change their order.
- Product names (Condu, macOS, Spotify…) are not translated.

The files were taken from the source project (MIT); they may hold lines that
are specific to Windows and not used in Condu.
