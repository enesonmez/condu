# Condu: notes for coding agents and contributors

Condu is an "island" for Apple Silicon Macs: it sits at the top of the
screen, opens when the pointer rests on it and offers tabs. It is a native
macOS app, written in Swift and AppKit, with no third-party dependencies.

The look of its first versions was inspired by an app for Windows, and some of its
translations come from it. That app's name appears only in `THIRD-PARTY-NOTICES.md` and the README's
Licence section; everywhere else it is called "the source
project". It is a read-only reference: not built, not run. No code or layout is
taken from other notch apps. `LICENSE` holds Condu's own licence and nothing
else; what comes from others goes into `THIRD-PARTY-NOTICES.md` with its
licence text, and the build puts both files into the app.

## Rules that are not up for negotiation

The user set these. If you cannot build a feature without breaking one of
them, do not build the feature; write down the situation.

1. **Size ≤ 10 MB** (10240 KB, `scripts/check-size.sh`). No large resource
   files, embedded frameworks or libraries.
2. **Public APIs only.** No private frameworks, no `dlopen`, no
   `NSClassFromString`, no undocumented calls. A tile with no public
   counterpart opens the matching page of System Settings
   (`SystemSettings.Page`).
3. **System files are not touched.** No administrator rights, no `sudo`, no
   privileged helper, no system extension. Nothing is written to other apps'
   settings (no `defaults write`, no `CFPreferencesSet…`).
4. **Every file write goes through `FileGate`**
   (`Sources/ConduCore/FileGate.swift`). No writing, moving or deleting
   directly with `FileManager` or `Data.write`. A result for the user is made
   in `gate.workFolder()` and handed over with `gate.deliver`.
5. **Processes are started only through `Sources/ConduKit/System/Run.swift`,**
   and only those on its list (`RunTool`). Nowhere else `Process()`, `NSTask`,
   `posix_spawn` or `system()`. Other apps are asked with Apple Events from
   inside the app, not through `osascript`.
6. **No Dock feature.** The macOS Dock is not changed, hidden or imitated; the
   source's dock, Jump Lists, tray icons and Win+1–9 are out of scope. (The row
   of picked apps in Search, which the user asked for, is Search's own
   shortcut: it neither reads the Dock nor stands in for it.)
7. **The deployment target is macOS 12.0, arm64 only.** Every newer API is
   guarded with `#available`, and a path is left for the older versions.
8. **No `async/await`.** The language mode is Swift 5. Background work uses
   `DispatchQueue`.
9. **No SwiftUI, no third-party dependencies.** `Package.swift` has no
   `dependencies`.
10. **Defaults are cautious.** Start at login and the update check come
    switched off; until an update address is given, updating never runs. A
    feature that needs a macOS permission never asks for it on its own.
11. **Nothing is pushed without the user's approval.** Commit locally. Before
    every `git push` (and anything else that publishes: a pull request, a tag,
    a release) ask the user and wait for a clear yes. A yes is for that push
    only; the next one is asked for again.

`make gates` looks for rules 1–5 and 7–9 in the source and in the built
binary, for anything that asks the internet outside
`Sources/ConduKit/System/Net.swift`, and for the document rules below. If a
line the scan stops at is truly needed and harmless, `// allowed: <reason>` is
written at its end; do not use this at will.

## Every fact has one home

A fact is written down in full in one place only. Everywhere else there is a
link to it, or nothing. A copy is a copy nobody will update: do not add one
"for completeness", not in the other language either.

| What | Its home | Language |
|---|---|---|
| The rules, the commands, this table | `CLAUDE.md` | English |
| How to work in one area (a tab, an adapter, a test…) and its pitfalls | `.claude/rules/` | English |
| How Condu is to look: every tab in every state, the colours, the icon | `design/` | Turkish |
| What a source file is for and why it is the way it is | the comment at its top | English |
| What Condu is and how to get it: the front page, kept short | `README.md` | English |
| How it is used: every tab, setting and key, common questions | `docs/GUIDE.md` | English |
| What works; what has not been tried for real ("Not proven yet"); today's number of tests and size | `docs/STATUS.md` | English |
| What is read, what is kept, what goes online | `docs/PRIVACY.md` | English |
| What the app can change, the layers that stop it, permissions, starting programs, sealing | `SECURITY.md` | English |
| The checklist for a change, how a commit message is written, branches, version numbers, how a release is made, how to translate | `CONTRIBUTING.md` | English |
| What changed and when, with the numbers measured then | `CHANGELOG.md` | English |
| The phases, their gate, what comes next | `docs/ROADMAP.md` | English |
| How the app is built today, as far as the code doesn't show it | `docs/TEKNIK-TASARIM.md` | Turkish |
| How it is tested, when each live test last ran, what to try by hand | `docs/TEST-PLANI.md` | Turkish |
| Why a decision was taken | `docs/adr/` | Turkish |
| How code, the interface, texts and documents are written | `docs/STIL-REHBERI.md` | Turkish |
| Size, memory and processor use as they are today, and what measuring taught | `docs/footprint.md` | Turkish |
| History: what was done before 0.1.0, every old measurement, what passed by hand | `docs/archive/` | as it was written |

- **One copy is on purpose:** the guide's short tables of permissions, of what
  goes online, of the data folder and of performance, for a reader who opens
  nothing else. Change them together with `SECURITY.md`, `docs/PRIVACY.md` and
  `docs/footprint.md`.
- **History is not a copy.** `CHANGELOG.md`, `docs/adr/` and `docs/archive/` say what was true
  that day and are not updated. The archive is long: open it only for a question about the
  past, and leave it out of a search (`':!docs/archive'`). An
  accepted ADR is not edited: a changed decision is a new ADR, and the old
  one's status says which one replaced it.
- When something was tried by hand: take it off "Not proven yet" in `docs/STATUS.md`,
  move it from `docs/TEST-PLANI.md` to the archive, add a line to `CHANGELOG.md`. Nothing else.
- Before you call a change done, look for what it made untrue:
  `git grep -n <the name of the function, setting or feature>` over `*.md`.
- Write what the code can't show: a reason, a trap of macOS, how files work together. What a
  name, a test or the guide already says is left out.

## Commands

The Command Line Tools alone are enough; Xcode is not needed. `make help`
lists the others; what you need most:

```sh
make app       # build/Condu.app: release build, arm64, signed
make test      # unit tests + drawing tests (ConduCoreTests, ConduKitTests)
make shots     # the drawing tests, with their pictures in build/shots
make design    # how every tab is to look, drawn before it is coded, in build/design
make pictures  # shots, then the README's and the guide's pictures and the tour (ffmpeg) into docs/pictures
make e2e       # builds the app, starts it and drives it end to end (E2ETests)
make gates     # size, compatibility, forbidden APIs, documents, language files
make all       # app, test, e2e, gates
make package   # dist/: the .zip and .dmg handed out, and the updates' signed feed
make release   # everything, then a draft on GitHub; ask first, as for a push
```

- Do not call `swift test` directly: `scripts/test.sh` gives the path to Swift
  Testing by hand, which the Command Line Tools need.
- `make signing` (a certificate) and `make update-key` (the key updates are
  signed with) put something into the user's keychain, once: only the user runs
  them.
- `make measure` shows a second island for about six minutes.
- `scripts/make-icon.swift` is run only when the icon changes.
- `CONDU_LOG=1` writes debug output to stderr; `CONDU_LANG=tr` forces the
  language; `CONDU_RESOURCES=<folder>` changes the resource folder.
- `.build/`, `build/` and `dist/` are not in git.

## Structure

| Target | What it holds |
|---|---|
| `Sources/ConduCore` | Pure logic. No AppKit; every rule can be tested without a screen. |
| `Sources/ConduKit` | The AppKit interface (`App/`, `Island/`, `UI/`, `Panels/`, `Settings/`) and the thin adapters that open onto macOS and the internet (`System/`). |
| `Sources/Condu` | Only `main.swift`: the call to `ConduApp.main()`. |
| `Tests/ConduCoreTests` | Unit tests. |
| `Tests/ConduKitTests` | Drawing tests that open no window. |
| `Tests/E2ETests` | Tests that start the built app and drive it over a control socket. |

Every file in `Sources/` starts with a comment that says what it is for and why. To find the
one you need: `head -3 Sources/ConduCore/*.swift Sources/ConduKit/*/*.swift`.

- **One UI thread.** Anything slow is done on a background queue and the
  result comes back to the main queue. Do not make the main thread wait.
- **The island** is a borderless `NSPanel` that does not activate. `Placement`
  works out where it is and how big; the input is measured from the screen, and
  no model name appears anywhere.
- **Drawing** happens only when something has changed. While a tab draws, it
  also says what can be clicked.
- **A closed tab costs nothing.** What a tab needs starts in `opened()` and
  stops in `closed()`.
- **The settings** are the `config.toml` file; edits take effect at once.

## Read this before you work in an area

Claude Code loads these by itself when you open a matching file. With another
tool, or when you plan before opening files, read the one you need.

| File | When |
|---|---|
| [.claude/rules/design.md](.claude/rules/design.md) | anything that changes what the user sees |
| [.claude/rules/tabs.md](.claude/rules/tabs.md) | a tab, the island, drawing, popups |
| [.claude/rules/settings-and-words.md](.claude/rules/settings-and-words.md) | a setting, a text the user sees, a translation |
| [.claude/rules/macos-and-internet.md](.claude/rules/macos-and-internet.md) | an adapter onto macOS, a permission, the Keychain, a request |
| [.claude/rules/files-and-programs.md](.claude/rules/files-and-programs.md) | writing files, starting a program, the Tools tab |
| [.claude/rules/tests.md](.claude/rules/tests.md) | any test |

## When a change or a phase is done

- What changes the look is drawn in `design/` first and coded only after the user's yes
  ([.claude/rules/design.md](.claude/rules/design.md)).
- Every feature is tested at three levels: unit, drawing, end to end. If one
  is missing, the feature does not count as finished.
- The checklist for a change is in [CONTRIBUTING.md](CONTRIBUTING.md), the gate
  that closes a phase in [docs/ROADMAP.md](docs/ROADMAP.md). Which phase is next
  stands there too; a phase starts only when the user says so.
- Commit messages follow Conventional Commits, in English: `fix(island): find
  its place on a hidden menu bar`. The types, the scopes and the rest are in
  [CONTRIBUTING.md](CONTRIBUTING.md#commit-messages); read them before you
  commit. Closing a phase can be a single commit.
- `build/`, `.build/`, personal data and keys do not go into a commit. No
  person's name, address or home folder path is written into a document (but the
  owners' GitHub names at the top of the README, and names a licence asks for).
- Only what exists in the code today is described as working; what was not
  tried for real is said to be so.
