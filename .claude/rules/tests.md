---
paths:
  - "Tests/**"
  - "scripts/{test,e2e,pictures}.sh"
  - "scripts/hoist-mutating.py"
---

# Tests

Every feature is tested at three levels; if one is missing, the feature does
not count as finished. Which tests there are, what they prove and cannot, and the
live tests are in [TEST-PLANI.md](../../docs/TEST-PLANI.md) (in Turkish).

- Tests are written with Swift Testing (`import Testing`, `@Test`, `#expect`).
  A test's name is a sentence that describes the behaviour
  (`aReminderIsNotPushedAsideByTheVolume`).
- They run one at a time (`--no-parallel`): the drawing tests use AppKit, the E2E
  tests share one place on the screen.
- **No limit in milliseconds:** GitHub's Macs are slower, and shared. What must be quick is measured beside
  the slow way on the same Mac (`aLookAheadTakesNoLongerForAFullCalendar`), or its work is counted.
- **No waiting to show that something has not happened yet:** a busy Mac waits longer than it was told. Ring the
  timer by hand (`canvas.rest?.fire()`), or move `Now.offset`. Waiting for what does come is fine, with a limit of seconds.
- Swift Testing allows no `mutating` call inside `#expect(...)`: make it on the
  line above. `scripts/hoist-mutating.py` does this for a whole test file.

## Unit (`Tests/ConduCoreTests`)

The logic is in pure functions and its test is there. No screen, no clock of
the Mac's, no network: the test hands them in. That is a fixed `ScreenInfo` for
each kind of Mac, the time through `Now.offset`, and the text a service would
answer. Logic taken over from the source project brings its tests along.

## Drawing (`Tests/ConduKitTests`)

- `Draw.panel(panel, "name")` draws the tab without opening a window; a crash,
  empty output and overflow (`Painter.overflow`) fail the test. Every tab is
  drawn at the usual width (`Draw.usual`, 608) and the narrowest (`Draw.narrow`,
  468), empty, with a few things and with many (scrolling), with long values, in
  each of its states, and in the light theme where that matters; always with
  made-up content. Look at the pictures of `make shots` yourself too: a test sees
  neither alignment nor legibility nor colours.
- `Draw.panel` and `FakeHost.show` also draw what they are given in every other
  language (`Languages.swift`). A text that is whole in English may be cut in
  none: shorten the translation, not the test.
- `FakeHost` stands in for the island (a temporary data folder, the popups that
  were shown; `keep`/`kept` put a file into the folder and read it), `TestClock`
  sets the clock and moves it forward, `Draw.click` presses on the drawn region,
  `TextWork.count` tells what was measured, drawn and folded (for a search) as text.
- `FakeHost` puts a stand-in behind everything that reaches out
  (`services.slots`): `NoNet` (no answer to anything), `MemoryDesktop` (`sets`:
  what was put up; `refuses`: macOS says no), `Work.inline` (slow work runs on the
  spot), a seal whose key is a file in the test's folder, `FakeSources` (apps,
  files; `gone`: those that are not there), `FakeBoard`, `FakeVolumes` and the
  scripted adapters below. So a test that forgets one reads nothing of this Mac,
  starts no program and converts no file. A test that wants to say what they answer takes
  its own: a `FakeNet` in `services.slots["net"]` (it remembers every address
  asked), `host.fakeSources()`, `host.fakeBoard()`, `host.fakeVolumes()`,
  `host.fakeMusic()`, `host.fakeUsage()`, `host.fakeProcesses()`,
  `host.fakeNotices()`, `host.fakeSeal(locked:)`, `host.services.scriptControls()`.
- `ConvertTests.swift` names the real converter, on made-up files in a folder of
  its own (its LibreOffice is a `ScriptedRunner` that writes a result);
  `RunTests.swift` the real `MacRunner`, on harmless programs (`MacRunner(paths:)`);
  `SealTests.swift` the real seal, on a Keychain file of its own. The few tests
  that read the real Mac are listed in TEST-PLANI, section 3.
- A picture the README or the guide shows is added in `scripts/pictures.sh`, not by hand.

Each scripted adapter lies in the file of the real one and answers only what the
test says (`say…`: something changed). What it is told, and what a test reads:

| Stand-in | For | Told | Read |
|---|---|---|---|
| `ScriptedMusic` | `MacMusic` | `players`, `answers`, `art`, `permissions`; `say`: a player's notice; `slow`: answers wait in `late` | `asked`, `sent` |
| `ScriptedControls`, `…Bluetooth`, `…Wireless`, `…Power` | `MacAudio`, `MacWifi`, `MacBluetooth`, `MacWireless`, `MacPower`, `MacAppearance`, `MacKeys` | volume, outputs, microphone, networks, devices, battery, dark, what is allowed; `refusesPower`, `refusesConnect`, `refusesDark`; `press`: a key | `did` |
| `ScriptedProcesses` | `MacProcesses` | `samples`, `endable`, `stubborn` | `quits`, `forced` |
| `ScriptedUsage` | `MacUsage` | `app` in front, `apps`, `idleMs`, `playing`; `say`: front, away, back | `watched` |
| `ScriptedNotices` | `MacNotices` | the list, or `needsAccess`, `unreadable`; `say`: the file changed | `reads` |
| `ScriptedRunner` | `MacRunner` | `tools` there are, `answer` (without one every run works and prints nothing) | `ran` |
| `ScriptedScreen` | `MacScreen` | `permissionNow`, `answer` to macOS' question, `result`, `during` a picture | `questions`, `captures` |
| `ScriptedPicker` | `MacPicker` | the next `files`, `folder` | `asked` |
| `ScriptedConverter` | `MacConverter` | `office`, `outcome`, `parts` | `asked` |

## End to end (`Tests/E2ETests`)

- `Condu()` starts the real app with its own temporary data folder; it is driven
  with `open("notes")`, `click("todo.fold")`, `type("cal.new", "tea", commit: true)`,
  `send("clock", ["advance": 600.0])`, `state()`, `panel("notes")`, `shot()` and
  `restart()`, through the same code a click and the keyboard go through. The
  commands and the socket are in TEKNIK-TASARIM.md, section 16.
- A link to open, a file to show in Finder and a sound are only noted down
  (`opened()`). The clipboard, the sealing key (`seal.key`) and the screenshots
  folder are the test's own.
- A feature that goes online is driven against `StubServer`, a small web server
  on 127.0.0.1 that remembers what was asked, so a test can also say what was
  *not* asked (`NetE2E.swift`). A redirect is followed only to the same port.
- A feature that talks to macOS is driven through its scripted adapter:
  `app.send("service", ["music": …])`, and likewise `usage`, `processes`,
  `notices`, `controls`, `seal`, `desktop`, `screen`, `picker` and `runner`,
  tell it what to answer and give back what was asked of it. `runner` must
  report nothing, except in `UpdateE2E.swift`: there `ditto` really runs
  (`ScriptedRunner.real`), on an update signed with the test's own key, for a copy
  of the built app in the test's own folder.
- `--e2e` only starts together with `--data-dir`, and not on the usual data
  folder (`ConduApp.main`). Every adapter is then the scripted one
  (`AppServices.adapters`), except the search, the drives, the clipboard (one of the
  test's own) and the converter: the real `MacConverter` behind the scripted
  runner, so a test converts pictures it made itself. No key is
  registered; ask for what a key does through the socket.
- The tests' island opens and closes at the top of the screen beside the user's
  own. It heeds only the tests (`heedOnlyTests`), not the pointer, the lock or an
  app in full screen: else any click on the Mac closes it and fails the test.

## What no test may do

- They run on the user's own Mac. No test writes to their data folder,
  documents, Pictures or settings, only to folders of its own.
- No test reaches the internet, changes the real desktop, moves the real volume
  or takes a screenshot, except the live tests, which run only when asked for by
  hand, send only made-up things and put back what they changed.
- Wi-Fi, Bluetooth and dark mode are never changed, no player is asked or told
  anything, no event tap is made, no app is ended, the user's Notification Centre
  is never read. That is what the scripted adapters are for.
- No test makes macOS ask for a permission: `CGRequestScreenCaptureAccess`,
  `requestWhenInUseAuthorization`, IOBluetooth never run, and Apple events go
  only to the test's own process (`MacMusic.ask`, `send`, `MacAppearance.setDark`); Accessibility is only
  looked at (`Trust.full`).
- A test that needs a permission runs only if the user has given it; otherwise
  it is reported as "waiting for permission", not counted as passed.
- The app starts no real program in a test but `ditto` (above) and, in its live
  test, `screencapture`. LibreOffice is never started. A test itself starts, on
  files of its own, only Condu, `RunTests`' harmless programs, `sandbox-exec`,
  `hdiutil` (a disk Finder doesn't show, taken away again), `security`, `ditto`,
  `zip`, `codesign`, the signing scripts and `python3` (wants the same key).
- No one's real data (the clipboard, window titles, network names, file names)
  goes into tests, pictures or logs. The user's Keychain and clipboard are never
  touched. File names are not searched (`[search] files = false`, or a fake); the
  scenarios of Search read the names of this Mac's apps, nothing else.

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
| `CONDU_LIVE_…=1` | runs the live tests: which, and when each last ran, is in TEST-PLANI, section 6 |
