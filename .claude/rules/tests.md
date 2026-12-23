---
paths:
  - "Tests/**"
  - "scripts/{test,e2e,pictures}.sh"
  - "scripts/hoist-mutating.py"
---

# Tests

Every feature is tested at three levels; if one is missing, the feature does
not count as finished. Which tests there are, what they prove and what they
cannot is in [TEST-PLANI.md](../../docs/TEST-PLANI.md) (in Turkish).

- Tests are written with Swift Testing (`import Testing`, `@Test`, `#expect`).
  A test's name is a sentence that describes the behaviour
  (`aReminderIsNotPushedAsideByTheVolume`).
- They run one at a time (`--no-parallel`): the drawing tests use AppKit, and
  the E2E tests share the same corner of the screen.
- Swift Testing does not allow a `mutating` call inside `#expect(...)`; make the
  call on the line above and test the result. `scripts/hoist-mutating.py` does
  this for a whole test file.

## Unit (`Tests/ConduCoreTests`)

The logic is in pure functions and its test is there. No screen, no clock of
the Mac's, no network: the test hands them in.

## Drawing (`Tests/ConduKitTests`)

- `Draw.panel(panel, "name")` draws the tab without opening a window; empty
  output and overflow (`Painter.overflow`) fail the test. Every tab is drawn at
  the usual width (`Draw.usual`) and at the narrowest (`Draw.narrow`), with long
  values and made-up content. Look at the pictures of `make shots` yourself too.
- `Draw.panel` and `FakeHost.show` also draw what they are given in every other
  language (`Languages.swift`), so a test in Turkish alone is no longer needed.
  In each no text may be cut that is whole in English: shorten the translation,
  not the test.
- `FakeHost` stands in for the island (`keep`/`kept` put a file into the data
  folder and read it), `TestClock` sets the clock and moves it forward,
  `Draw.click` presses on the drawn region, `TextWork.count` tells what was
  measured, drawn and folded (for a search) as text.
- `FakeHost` puts a stand-in behind everything that reaches out: `NoNet`, a
  `MemoryDesktop`, `Work.inline` (slow work runs on the spot) and the scripted
  adapters. So a test that forgets one reads nothing of this Mac, starts no
  program and converts no file. A test that wants to say what they answer takes
  its own: a `FakeNet` in `services.slots["net"]`, `host.fakeMusic()`,
  `host.fakeUsage()`, `host.fakeProcesses()`, `host.fakeNotices()`,
  `host.fakeSeal(locked:)`, `host.services.scriptControls()`.
- Only `ConvertTests.swift` names the real converter, on made-up files in a
  folder of its own, and `SealTests.swift` the real seal, on a Keychain file of
  its own. `UpdaterTests.swift` runs macOS' own `codesign`, `ditto` and
  `security` on tiny made-up apps and a keychain file of its own.
- A picture the README shows is added in `scripts/pictures.sh`, not copied by
  hand.

## End to end (`Tests/E2ETests`)

- `Condu()` starts the real app with its own temporary data folder; it is
  driven with `app.open("notes")`, `app.click("…")`, `app.type(…)`,
  `app.panel("notes")` and `app.shot()`. The commands go through the same code a
  click and the keyboard go through.
- A feature that goes online is driven against `StubServer`, a small web server
  on 127.0.0.1 that remembers what was asked, so a test can also say what was
  *not* asked (`NetE2E.swift`).
- A feature that talks to macOS is driven through its scripted adapter:
  `app.send("service", ["music": …])`, and likewise `usage`, `processes`,
  `notices`, `controls`, `seal`, `desktop`, `screen`, `picker` and `runner`,
  tell it what to answer and give back what was asked of it. `runner` must
  report nothing, except in the updater's test: `ditto` is the one program that
  really runs under `--e2e` (`ScriptedRunner.real`), on an archive the test made.
- An update is driven on a copy of the built app in the test's own folder
  (`UpdateE2E.swift`), signed with a key made in the test.
- `--e2e` only starts together with `--data-dir`, and not on the usual data
  folder (`ConduApp.main`).
- With `--e2e` every adapter is the scripted one (`AppServices.adapters`)
  except the converter: the real `MacConverter` behind the scripted runner, so
  a test converts pictures it made itself. No key is registered; ask for what a
  key does through the socket.
- While E2E runs, the island opens and closes at the top of the screen. The
  user's own Condu and its data are not touched. The tests' island heeds only
  the tests (`heedOnlyTests`), not the pointer, the lock or an app in full
  screen: before, a click anywhere on the Mac closed it and failed whichever
  test ran.

## What no test may do

- No test reaches the internet, changes the real desktop, moves the real volume
  or takes a screenshot unless it is asked for by hand with a variable below;
  those that do send only made-up things and put back what they changed.
- Wi-Fi, Bluetooth and dark mode are never changed, no player is asked, no key
  is taken, no app is ended, Notification Centre is never read, LibreOffice is
  never started.
- No one's real data (the clipboard, window titles, network names, file names)
  goes into tests, pictures or logs. The user's Keychain and clipboard are never
  touched.
- A test that needs a permission runs only if the user has given it; otherwise
  it is reported as "waiting for permission", not counted as passed.

## Variables

| Variable | What it does |
|---|---|
| `CONDU_SHOTS=<folder>` | where the drawing tests write their PNGs |
| `CONDU_LANG=<code>` | with `CONDU_SHOTS`: the pictures of that language as well, in a folder of its name |
| `CONDU_APP=<path>` | the bundle E2E drives |
| `CONDU_PASTEBOARD=<name>` | the app watches a clipboard of that name instead of the user's (E2E sets it) |
| `CONDU_SEAL=locked` | E2E: the sealing key starts locked |
| `CONDU_UPDATE_KEY=<base64>` | read only with `--e2e`: the public key updates are checked with, in place of `Updater.key` |
| `CONDU_FEED`, `CONDU_PACKAGE` | set by `scripts/package.sh`: the feed and the package it just made, for `theFeedJustMadeIsOneThisConduTakes` |
| `CONDU_KEYCHAIN=<file>` | `update-key.sh`, `sign-update.sh` and `package.sh` use that keychain instead of the user's |
| `CONDU_NET=<http://127.0.0.1:port>` | read only with `--e2e`: every request goes to that stub as `/<real host>/<path>?<query>`. Without it nothing is answered (`NoNet`). `live` asks the real services, only for the check made by hand |
| `CONDU_LIVE_NET=1` | runs the tests that ask the real services |
| `CONDU_LIVE_DESKTOP=1` | runs the one that changes the real desktop and puts it back |
| `CONDU_LIVE_AUDIO=1` | runs the one that moves the real volume by a quarter of a key's step and puts it back |
| `CONDU_LIVE_SCREEN=1` | runs the one that starts the real `screencapture` for 8 × 8 points and deletes the picture |
