# Condu: notes for coding agents and contributors

Condu is an unofficial adaptation, for Apple Silicon Macs, of an app written
for Windows (MIT; which one, and what was taken from it, is in
[docs/ANALIZ.md](docs/ANALIZ.md)): an "island" that sits at the top of the
screen, opens when the pointer rests on it and offers tabs. It is a native
macOS app, written in Swift and AppKit, with no third-party dependencies. The
source project's name appears only in `LICENSE`, the README's Licence section,
`Info.plist` and `docs/ANALIZ.md`; everywhere else it is called "the source
project".

The [README](README.md) tells the user what the app does. This file tells how
it works and what to watch out for. Keep it true: if you change something that
is described here, change it here too.

## Rules that are not up for negotiation

These are the rules the user set. If you cannot build a feature without
breaking one of them, do not build the feature; write down the situation.

1. **Size ≤ 10 MB.** `scripts/check-size.sh` checks the 10240 KB limit. Today
   the app is about 2.9 MB (2,959 KB in files after Phase 4). Do not add
   large resource files, embedded frameworks or libraries.
2. **Public APIs only.** No private frameworks, no `dlopen`, no
   `NSClassFromString`, no undocumented calls. A tile with no public
   counterpart opens the matching page of System Settings
   (`SystemSettings.open`).
3. **System files are not touched.** No administrator rights, no `sudo`, no
   privileged helper, no system extension. Nothing is written to other apps'
   settings (no `defaults write`, no `CFPreferencesSet…`).
4. **Every file write goes through `FileGate`.** No writing, moving or
   deleting directly with `FileManager` or `Data.write`. The only exception is
   `Sources/ConduCore/FileGate.swift` itself. A result for the user (a
   converted file, a screenshot) is made in a work folder of Condu's own
   (`gate.workFolder()`) and handed over with `gate.deliver`, which never
   writes over anything and refuses system places and the Library.
5. **Processes are started only through `Sources/ConduKit/System/Run.swift`.**
   Nowhere else are `Process()`, `NSTask`, `posix_spawn` or `system()` used.
   What may be started is the list in that file (`RunTool`): macOS'
   `screencapture`, and LibreOffice's `soffice` if the user installed it. A
   program is started by its full path with its arguments as a list, never
   through a shell. AppleScript is run inside the app with `NSAppleScript`,
   not through `osascript`.
6. **No Dock feature.** The macOS Dock is not changed, hidden or imitated. The
   source's dock, Jump Lists, tray icons and Win+1–9 are out of scope.
7. **The deployment target is macOS 11.0, arm64 only.** Every newer API is
   guarded with `#available`, and a path is left for the older versions.
8. **No `async/await`.** The language mode is Swift 5. The concurrency library
   does not exist on macOS 11; `scripts/check-compat.sh` checks that the
   binary does not link to it. Background work is done with `DispatchQueue`.
9. **No SwiftUI, no third-party dependencies.** `Package.swift` has no
   `dependencies`.
10. **Defaults are cautious.** Start at login and the update check come
    switched off. Until an update address is given, updating never runs.
11. **Commits are local.** Nothing is sent to a remote repository (no
    `git push`).

`scripts/check-forbidden.sh` looks for rules 2–5 in the source and in the
built binary, and for anything that asks the internet outside
`Sources/ConduKit/System/Net.swift`. If a line is truly needed and harmless, `// allowed: <reason>`
is written at its end; do not use this at will.

## Commands

The Command Line Tools alone are enough; Xcode is not needed.

```sh
make build     # debug build
make app       # build/Condu.app: release build, arm64, ad hoc signed
make test      # unit tests + drawing tests (ConduCoreTests, ConduKitTests)
make shots     # runs the drawing tests, writes the pictures under build/shots
make pictures  # shots, then copies the pictures the README shows into docs/pictures
make e2e       # builds the app, starts it and drives it end to end (E2ETests)
make gates     # size + compatibility + forbidden API scan
make all       # app, test, e2e, gates
make clean
```

- Tests are written with Swift Testing (`import Testing`, `@Test`, `#expect`).
  With the Command Line Tools the path to this framework has to be given by
  hand; `scripts/test.sh` does that. Do not call `swift test` directly, use
  the `make` targets.
- Tests run one at a time (`--no-parallel`): the drawing tests use AppKit, and
  the E2E tests share the same corner of the screen.
- The `Makefile` has `make measure` and `make package` targets, but
  `scripts/measure.sh` and `scripts/package.sh` are not written yet (Phase 6).
- `scripts/make-icon.swift` is run only when the icon changes.
- Swift Testing does not allow a `mutating` call inside `#expect(...)`; make
  the call on the line above and test the result. `scripts/hoist-mutating.py`
  is a helper that does this for a whole test file.
- Environment variables: `CONDU_LOG=1` writes debug output to stderr;
  `CONDU_LANG=tr` forces the language; `CONDU_SHOTS=<folder>` is where the
  drawing tests write their PNGs; `CONDU_APP=<path>` is the bundle E2E drives;
  `CONDU_RESOURCES=<folder>` changes the resource folder;
  `CONDU_PASTEBOARD=<name>` makes the app watch a clipboard of that name
  instead of the user's (E2E sets it).
- The internet and the desktop in tests: `CONDU_NET=<http://127.0.0.1:port>`
  is read only with `--e2e`; every request of the app then goes to that stub
  as `/<real host>/<path>?<query>` (`Tests/E2ETests/StubServer.swift`).
  Without it the tests' Condu answers nothing at all (`NoNet`). The value
  `live` asks the real services and is only for the check made by hand.
  `CONDU_LIVE_NET=1` runs the tests that ask the real services (4 in
  `LiveTests.swift`, 1 in `NetE2E.swift`); `CONDU_LIVE_DESKTOP=1` runs the one
  test that changes the real desktop and puts it back; `CONDU_LIVE_AUDIO=1`
  runs the one test that moves the real volume by a quarter of a key's step
  and puts it back (`LiveAudio` in `LiveTests.swift`). Without these the six
  tests in `make test` and the one in `make e2e` are skipped. With `--e2e` the
  desktop is always a `MemoryDesktop`: only remembered, the real one is never
  changed; and everything of macOS that Phase 4 talks to is a scripted
  adapter (see "Things to watch out for").
- `scripts/pictures.sh` names which drawing-test picture becomes which file in
  `docs/pictures/`. A picture the README shows is added there, not copied by
  hand.
- `.build/`, `build/` and `dist/` are not in git.

## Structure

| Target | What it holds |
|---|---|
| `ConduCore` | Pure logic. No AppKit; every rule can be tested without a screen. |
| `ConduKit` | The AppKit interface and the thin adapters that open onto macOS. |
| `Condu` | Only `main.swift`: the call to `ConduApp.main()`. |
| `ConduCoreTests` | Unit tests. |
| `ConduKitTests` | Drawing tests that open no window (`Support.swift`: `FakeHost`, `Draw`). |
| `E2ETests` | Tests that start the built `.app` and drive it over the control socket (`Harness.swift`). |

`Sources/ConduCore/`:

| File | Job |
|---|---|
| `Placement.swift` | Where the island is on screen and its size in every state (`ScreenInfo` → `IslandLayout`) |
| `Presence.swift` | Is it hidden, what size is it when closed, how long must the pointer wait |
| `Motion.swift` | `Spring`, `Scroll`, `Now` (the clock the tests move forward) |
| `Geometry.swift` | `Rect` (from the top left corner, in points) |
| `Hit.swift` | `Action`, `HitRegion`, `HitMap` |
| `Popups.swift` | `Popup`, `PopupQueue`, `LaunchOptions` |
| `Config.swift`, `TOML.swift`, `ConfigEdit.swift` | Setting types and reading them; the TOML subset; single-key editing |
| `SettingsModel.swift` | The pages and rows of the Settings window (pure data) |
| `Theme.swift`, `PanelID.swift` | Colour sets; the tabs' names, titles and symbols |
| `FileGate.swift`, `Kept.swift` | The only write gate; atomic JSON files in the data folder, and `Log` |
| `Calendar/` | `Dates` (day, month, `WallClock`), `Words` (parsing "call mum 6pm"), `Reminders` (the list of reminders); for followed calendars: `ICS` (reading a calendar file), `Repeat` (RRULE: the days a repeating event falls on), `Zones` (time zones by name, with the table of Windows' names), `Feeds` (which links are taken, the state, what is on a day, the providers' steps) |
| `NetRules.swift` | What may be asked of the internet: https only, the User-Agent, the size limit, redirects, the stub's address under test |
| `Weather.swift` | Open-Meteo: the addresses, reading the answers, the units |
| `Wallpapers.swift` | `WallSources` (sections, the day's list, addresses, `safeID`), `WallDesk` (which picture the desktop shows, the user's own, what may be deleted), `WallChanges` (one change at a time), `WallColours` (a theme from a picture) |
| `Lyrics.swift` | LRCLIB: reading timed lines, which line is sung, what is asked (the Music tab shows them) |
| `MusicLogic.swift` | `Track`, `MusicLogic`: reading a player's notice and its own answer, where playback is now, which player to show, what a button does at once, and the AppleScript texts said to a player |
| `ControlsLogic.swift` | Quick Controls without the Mac: the tiles for a state (`ControlTile`), what a volume key does to the level, the order of the Wi-Fi and Bluetooth lists, and the words of the popups that come from the Mac |
| `TaskLogic.swift` | `TaskLogic` (which processes are one app, shares, order, finding by name), `History` (the last 60 readings of a graph), `EndState` (the steps of ending an app) |
| `ScreenTime.swift` | `ScreenLog` (what is kept: per day and app, milliseconds in front and behind) and `ScreenCounter` (turns looks at the Mac into the log; sleep and an empty chair are not counted) |
| `Notices.swift` | `Notice`, `NoticeStore` (the list, grouped by app; closing, muting, what is news) and reading one record of Notification Centre |
| `NotesTodos.swift` | The model of notes and tasks, their order and their limits |
| `Calc.swift` | Sums typed into Search |
| `SearchLogic.swift` | `SearchResult`, `SearchRank` (scoring and order), `SearchRecents`, `SettingsPages` (macOS' Settings pages and their addresses) |
| `ShelfClip.swift` | `Shelf`, `ClipItem` and `ClipStore` (clipboard history and its limits), `Countdown` (the timer) |
| `I18n.swift` | Languages, `tr`, `trf` |
| `Version.swift` | The version (the build script reads it from here) |

`Sources/ConduKit/`:

| Folder | Job |
|---|---|
| `App/` | `ConduApp` (the app, the menu bar icon), `ConfigStore`, `AppServices`, `ControlServer`, `SystemPopups` (the popups that come from the Mac: volume, microphone, charger, Wi-Fi, Bluetooth, and with Accessibility the volume keys and Caps Lock) |
| `Island/` | `IslandController` (the island), `IslandCanvas` (the window and the view), `IslandParts` (tab row, pop-up drawing, clock), `RhythmBars` (the three bars beside a song, moved by macOS) |
| `UI/` | `Painter`; `Helpers` (`DateText`, `Debounce`, `p.struck`, `p.tag`, `p.heading`); `SVGIcon` (a small SVG reader for `Resources/brands`, because `NSImage` reads SVG only from macOS 13) |
| `Panels/` | `Panel`, `PanelHost`, `Services`, `PanelFactory`, `PanelRegistry`; every tab goes here: `NotesPanel`, `TodoPanel`, `CalendarPanel` (with `CalendarFeeds`: fetching and keeping the followed calendars, the note before an event), `SearchPanel`, `AIPanel`, `ShelfPanel`, `ClipboardPanel`, `WidgetsPanel` (with `WeatherTile` and its `SkyPicture`), `WallpapersPanel` (with `WallpaperJobs`: its slow work, one job at a time), `MusicPanel`, `ControlsPanel`, `TaskPanel`, `ScreenTimePanel`, `NotificationsPanel` |
| `Settings/` | The Settings window |
| `System/` | The adapters onto macOS and the internet: `Screens`, `LoginItem`, `Hotkeys` (keys that work in every app), `SearchSources` (apps, file names from the Mac's index; also `Clipboard`/`MacPasteboard`), `Seal` (`KeychainSeal`, `ScriptedSeal`, `MacVolumes`, `Chime`), `Net` (`NetSource`, `URLNet`, `NoNet`, and `Work`: where slow work is done and how its result comes back), `Desktop` (`Desktop`, `MacDesktop`, `MemoryDesktop`, `PictureTools`), `LyricsSource`; since Phase 4 `MusicSource` (`MacMusic`: the players' notices and AppleScript; `ScriptedMusic`), `Controls` (`AudioSource`, `WifiSource`, `BluetoothSource`, `PowerSource`, `AppearanceSource`, `KeySource` with their `Mac…` classes, `Watchers`, `ScriptedControls`), `Processes` (`ProcessSource`, `MacProcesses`, `ScriptedProcesses`), `Usage` (`UsageSource`, `MacUsage`, `ScriptedUsage`), `NoticeSource` (`NoticeSource`, `MacNotices`, `ScriptedNotices`); `Permission` (where a permission stands, without asking); later `Run` and others |

Every file starts with a header comment that says what it is for and why it is
the way it is. Read that first. The design in detail:
[docs/TEKNIK-TASARIM.md](docs/TEKNIK-TASARIM.md) (in Turkish).

## How it works (in short)

- **One UI thread.** `ConduApp` holds the settings, the island, the Settings
  window and the menu bar icon. Anything slow is done on a background queue
  and the result comes back to the main queue. `host.redraw()`,
  `host.show(_:)` and `host.liveChanged()` can be called from any thread. Do
  not make the main thread wait.
- **The island** is a borderless `NSPanel` that does not activate; it sits
  above the menu bar and on all Spaces. `Placement` works out where it is and
  how big; the input is measured from the screen (`Screens.info`), and no
  model name appears anywhere.
- **Drawing** happens only when something has changed. While a tab draws, it
  also says what can be clicked; a click is matched against that list. While
  something moves, a 60 Hz timer runs; when the movement ends, it stops.
- **A closed tab costs nothing.** What a tab needs starts in `opened()` and
  stops in `closed()`.
- **The settings** are the `config.toml` file; edits take effect at once. The
  Settings window changes only the one key in the text; comments and order
  stay.

## How to write a tab (panel)

1. Write a `Panel` subclass under `Sources/ConduKit/Panels/`. A complicated
   tab may have its own subfolder. Put the logic (parsing, ordering,
   arithmetic) into `ConduCore` as pure functions and test it there.
2. Add a line to the dictionary in `PanelRegistry.registerAll()`:
   `.notes: { NotesPanel(host: $0) }`. A tab that is not registered becomes a
   `ComingPanel` that says "Coming in a later version". For examples, look at
   `NotesPanel.swift` (the plainest), `CalendarPanel.swift` (work that goes on
   while the island is closed), `SearchPanel.swift` (background results, keys)
   `ShelfPanel.swift` (files dragged in and out), `WallpapersPanel.swift`
   (things fetched from the internet), `TaskPanel.swift` (the Mac read only
   while the tab is open) and `ControlsPanel.swift` (switches of the Mac
   behind adapters, and a permission that may be missing).
3. Draw with `Painter` inside `draw(_ p: Painter, _ r: Rect)`: `text`,
   `symbol`, `fill`, `card`, `button`, `iconButton`, `chip`, `toggle`,
   `slider`, `progress`, `empty`, `scroll`, `image`, `polygon`. Coordinates are in
   points, with the origin at the top left. Draw only inside the `r` you are
   given.
4. Everything that can be clicked is a hit region: `p.hit(rect,
   Action("delete", "note-42"))`. Call `hit` before drawing that region's
   content (so the highlight stays underneath). Ready-made controls such as
   `button`, `chip` and `toggle` do this themselves. The click lands in
   `act(_ action:)`; if dragging is needed, override `press(_:)`
   (`Press.phase`, `Press.fraction`). The ids `"tab"`, `"popup"`, `"scroll"`
   and `"island.open"` belong to the island; do not use them.
5. A text field: `p.field("title", in: rect, text: value, placeholder:
   tr("…"))`. Live, the view puts a real `NSTextField`/`NSTextView` there; in
   a picture the text is drawn. A change comes through `fieldChanged`, Enter
   through `fieldCommitted`. To give it the keyboard, `host.focus("title")`.
6. A scrolling list: `p.scroll(in:contentHeight:&scroll) { offset in … }`.
7. Everything that opens onto macOS is an adapter and is taken through
   `host.services`: `host.services.get("audio") { CoreAudioAdapter() }`. An
   adapter stands behind a protocol; tests put a fake one into
   `services.slots["audio"]`. The ones there are today: `searchSources`,
   `files`, `pasteboard`, `sealer(gate)`, `volumes`, `chime`, `net`, `work`,
   `desktop`, `lyrics`, and since Phase 4 `music`, `audio`, `wifi`,
   `bluetooth`, `power`, `appearance`, `keys`, `processes`, `usage` and
   `notices`. A tab does not call things like `NSPasteboard`, `URLSession`,
   Core Audio, CoreWLAN, `NSAppleScript` or `NSWorkspace`'s desktop calls
   directly, and opens or shows a file only through `host.open(url)` and
   `host.reveal(url)`. Whether a path exists and what its icon is come from
   `host.services.files` (`FileLook`);
   drives coming and going from `volumes.watch`. (The one direct call left is
   the Calendar tab listening for the Mac waking up.)

   A source that several things listen to (`audio`, `wifi`, `bluetooth`,
   `power`: the Quick Controls tab and `SystemPopups` both do) gives a token
   back from `watch` and takes it in `unwatch`:
   `let token = audio.watch { _ in … }`, later `audio.unwatch(token)`. The
   Mac is listened to while there is at least one listener (`Watchers`). The ones with a single listener (`music`,
   `usage`, `notices`) have a plain `watch` and `unwatch`. Every one of these
   has a scripted twin for tests (`ScriptedMusic`, `ScriptedControls`,
   `ScriptedProcesses`, `ScriptedUsage`, `ScriptedNotices`) in the same file.

   Slow work (a request, reading or cutting a picture) follows one pattern:
   take the adapters on the main thread (`let net = host.services.net, work =
   host.services.work`), do the work in `work.run { … }`, and come back with
   `work.main { … }`. Jobs that must go one at a time (changing the desktop,
   deleting files) use `work.inTurn`; the few AppKit calls in the middle of
   slow work go through `Work.onMain`. A request is `net.bytes(address, most:)`
   or `net.json(address)`; both give nil for anything that went wrong.
   `WeatherTile.swift` is the plainest example, `WallpaperJobs.swift` the
   fullest. What may be asked at all is in `NetRules`; a new host also means a
   new row in the README's "What goes online", in PRIVACY.md and in
   SECURITY.md.
8. Stored data is read and written with `Kept<T>("notes.json", gate:
   host.gate)`. While the user types, save after a short pause with
   `Debounce`, not on every key; in `closed()` and `stop()` write what is
   pending at once (`flush`). To open a link use `host.open(url)` (E2E catches
   this). For time use `Now.date`, `Now.uptimeMs` and `WallClock`, not
   `Date()`: the tests move the clock forward. Date and time texts are written
   with `DateText` (`Sources/ConduKit/UI/Helpers.swift`).
9. If it shows something in the closed island (like music), `isLive` and
   `drawClosed`; if it shows a count, `badge`; so that the island stays open
   while a field has the keyboard, `holdsOpen`. Work that must go on while the
   island is closed (reminders, the timer, watching the clipboard, reading
   the followed calendars again, the day's new wallpaper, counting screen
   time, hearing what a player says, new notifications) lives in
   `start()` and `stop()`. `keyboardField` names the field that takes the
   keyboard when the tab is opened by its key or by a click on its tab.
   Files dragged onto the island go to the tab whose `accepts(_:)` says yes
   (`dropped(_:on:)`); a region made with `p.hit(…, draggable: true)` can be
   dragged out (`dragItems`, `dragOperations`, `dragEnded`).
10. `debugState()` gives the summary E2E will look at: counts and names, never
    content.
11. Add a drawing test and an E2E scenario (below), and update the README.

If a new kind of tab is to be added (one that is not in `PanelID`): a case, a
title and symbols in `PanelID`; and `Config.laterPanels` and
`PanelID.listVersion`, so that it is added once for users who have their own
`panels` list.

## How to add a setting

1. `Config.swift`: a field and a default in the matching struct; reading it
   (together with its range) in `Config.parse`. An unknown key or a wrong
   value is reported and the default is used.
2. `SettingsModel.swift`: a row (`SettingRow`) in `pages()`, its value in
   `values()`. The row's id has the form `table.key`.
3. `everyRowHasItsOwnIdAndAValue` and `everyEditIsAcceptedByTheConfig` in
   `ShellLogicTests` cover the new row by themselves; they must stay green.
4. The label the user sees is shown with `tr`, so add a line to the language
   files (below).

To change a key in the file from code, use `host.setConfig(table:key:value:)`
or `ConfigStore.set`; the value is given as TOML (`ConfigEdit.literal`).

## Translation (i18n)

- The key is the English text itself: `tr("Quit Condu")`,
  `trf("{} items", count)`. Always call it with a string literal; do not pass
  a variable.
- The files are `Resources/lang/<code>.txt`: one `English text<TAB>translation`
  per line. A line that starts with `#` is a comment. Text with no translation
  shows in English.
- A translation may move `{}` within the sentence, or change the order with
  `{0}`, `{1}`.
- When you add new English text, add a line to all 11 language files (until
  Phase 6, at least to `tr.txt`; say in the CHANGELOG what is missing).
- Texts that come from macOS, from apps and from files, and the product name,
  are not translated.
- The files were taken from the source project. The new texts specific to
  Condu are translated into Turkish (the block at the end of `tr.txt`; Phase 3
  added six lines to it, Phase 4 another 32); the other ten files get them in
  Phase 6. The key
  consistency test (is every `tr` key in the code present in the files) will
  be added in Phase 6.

## What tests are expected

Every feature is tested at three levels; if one is missing, the feature does
not count as finished.

- **Unit** (`Tests/ConduCoreTests`): the logic is in pure functions and its
  test is there. A test's name is a sentence that describes the behaviour
  (`aReminderIsNotPushedAsideByTheVolume`).
- **Drawing** (`Tests/ConduKitTests`): `Draw.panel(panel, "name")` draws the
  tab without opening a window; empty output and overflow
  (`Painter.overflow`) fail the test. Every tab is drawn at the usual width
  (`Draw.usual`, 508) and at the narrowest (`Draw.narrow`, 468), with long
  values and made-up content. `make shots` writes the pictures; look at them
  with your own eyes too. `FakeHost` stands in for the island (`keep`/`kept`
  put a file into the data folder and read it), `TestClock` sets the clock to
  the wanted moment and moves it forward, `Draw.click` presses on the drawn
  region. `FakeHost` gives every test `NoNet`, a `MemoryDesktop` and
  `Work.inline`; a test that needs answers puts a `FakeNet`
  (`NetTabsTests.swift`) into `services.slots["net"]`. `FakeHost` also puts
  a scripted adapter behind everything of Phase 4, so a test that forgets
  one reads nothing of this Mac; a test that wants to say what they answer
  takes its own with `host.fakeMusic()`, `host.fakeUsage()`,
  `host.fakeProcesses()`, `host.fakeNotices()` or
  `host.services.scriptControls()`
  (`SystemTabsTests.swift`), and then tells the scripted adapter what the
  Mac "says". Without that the tab would reach the real Mac.
- **End to end** (`Tests/E2ETests`): `Condu()` starts the real app with its
  own temporary data folder; it is driven with `app.open("notes")`,
  `app.click("…")`, `app.type(…)`, `app.panel("notes")` and `app.shot()`. The
  commands go through the same code a click and the keyboard go through. A
  feature that goes online is driven against `StubServer` (a small web server
  on 127.0.0.1 that stands in for the internet and remembers what was asked,
  so a test can also say what was *not* asked); see `NetE2E.swift`. A feature
  that talks to macOS is driven through its scripted adapter: `app.send(
  "service", ["music": …])` and likewise `usage`, `processes`, `notices` and
  `controls` tell it what to answer and give back what was asked of it; see
  `SystemTabsE2E.swift` and `MusicControlsE2E.swift`.

Rules for live tests: no test reaches the internet, changes the real desktop
or moves the real volume unless it is asked for by hand (`CONDU_LIVE_NET=1`,
`CONDU_LIVE_DESKTOP=1`, `CONDU_LIVE_AUDIO=1`); those that do send only
made-up things and put back what they changed. Wi-Fi, Bluetooth and dark
mode are never changed in tests, no player is asked, no key is taken, no app
is ended and Notification Centre is never read (all tested with scripted
adapters). A few tests read the real Mac on every `make test`, read only and
looking at counts only: `theRealMacCanBeMeasured`,
`theRealMacSaysWhatIsInFrontWithoutBeingAskedInALoop` and
`theRealSwitchesCanBeReadWithoutTouchingThem`. A test that needs a
permission runs only if the user has given that permission; otherwise it is
reported as "waiting for permission", not counted as passed. Today no test
needs one: every path behind a permission is driven with a scripted adapter,
which also means it is not proven against the real thing (see "Status").
No one's real data (the clipboard, window titles, network names, file names)
goes into tests, pictures or logs. Details:
[docs/TEST-PLANI.md](docs/TEST-PLANI.md) (in Turkish).

## The phase gate

A phase closes only when all of these hold:

- [ ] `make test` is green (unit + drawing)
- [ ] `make e2e` is green; the skipped ones and those "waiting for permission"
      are written down one by one
- [ ] `make gates` is clean: size ≤ 10 MB, `minos 11.0`, arm64 only, no
      forbidden API
- [ ] The `make shots` pictures were looked at (usual and narrow width)
- [ ] `make pictures` was run, so the pictures in `docs/pictures/` are the
      current ones
- [ ] README.md describes what really works up to that point; later phases are
      under "Coming next"
- [ ] `CHANGELOG.md`, `docs/ROADMAP.md` and the documents that changed are up
      to date
- [ ] A local commit was made; no push

## Commit rules

- Local commits only. Never push.
- The message is in English and in the imperative: `Add the notes tab`, `Fix
  the island's place on a hidden menu bar`. The first line is short; if
  needed, the reason follows after a blank line.
- Closing a phase can be a single commit: `Phase 2: local tabs`.
- `build/`, `.build/`, personal data and keys do not go into a commit.

## Document language

- **In English:** `README.md`, `CONTRIBUTING.md`, `SECURITY.md`, `PRIVACY.md`,
  `CHANGELOG.md`, `CLAUDE.md`, `AGENTS.md` and `docs/ROADMAP.md`: the pages
  someone who comes from outside reads first.
- **In Turkish:** the internal design notes: `docs/ANALIZ.md`,
  `docs/TEKNIK-TASARIM.md`, `docs/TEST-PLANI.md`, `docs/STIL-REHBERI.md`,
  `docs/footprint.md` and everything under `docs/adr/`. Their file names stay
  as they are. An English page that links to one of them says "(in Turkish)".
- A new document follows the same split: English if it is at the top of the
  repository or meant for people outside, Turkish if it is an internal design
  note under `docs/`. No document is kept in two languages.
- Code names, commands, setting keys and comments in the code are in English.
- The source of the text the user sees is English, and it is translated with
  `tr`.
- No person's name, e-mail address, user name or home folder path is written
  into the documents. The test machine is only ever called "MacBook Air M2
  (Mac14,2), macOS 26.3.1".
- Only what exists in the code today is described as "working"; the rest is
  "planned".

## Things to watch out for

- `Painter.text` centres the text vertically in its rectangle. Give the text
  only the line height it needs, or use `top: true`.
- The content of the hanging island is narrower than `expanded_w`: the
  shoulders take 12 points on each side, and the tab's body is inset by
  another 14 points on each side.
- On a screen with a notch, the `topInset` at the top of the open island is
  under the notch; nothing is drawn there. `layout.content` already leaves it
  out.
- A pop-up that arrives while the island is open, hidden or paused is dropped.
  One that must be seen says `canWait: true` and is shown later.
- Text fields are placed after drawing, not during it
  (`IslandCanvas.setFields`). Do not add or remove views while drawing.
- `ConfigStore` watches the folder, not the file: editors write a new file and
  move it over the old one. A change is read after a 0.2 s wait.
- `ConfigStore.set` does not write a value that would raise the number of
  problems in the file.
- An ad hoc signed app may lose its macOS permissions at every rebuild; the
  permission may have to be given again before tests that need it.
- While E2E runs, the island opens and closes at the top of the screen; the
  user's own Condu and its data are not touched (a separate folder through
  `--data-dir`).
- A key that works in every app (`Hotkeys`) is not registered when the app
  runs with `--e2e`: the tests' copy takes no key from the user's apps. E2E
  asks for what the key does through the control socket instead.
- With `--data-dir`, the sealing key (for private clipboard copies and for
  the links of followed calendars) is a 0600 file `seal.key` in that folder;
  only the app with its usual data folder uses the login Keychain. A test
  never touches the user's Keychain or clipboard.
- macOS ties the Keychain key to the build that made it (ad hoc signature), so
  after every rebuild it would ask for the user's password. `seal` and `open`
  never let it: they give nil, and `sealer.asks` says why. Only
  `sealer.unlock()` lets macOS ask; call it in `work.run` (it waits for the
  answer) and only after the user's click. `kSecUseAuthenticationUIFail` and
  an `LAContext` without interaction do **not** stop that window for the login
  Keychain (tried on macOS 26); `SecKeychainSetUserInteractionAllowed` does,
  for reading only: changing anything about the item (even its name) asks all
  the same. Try such things on a Keychain in a `~/Library/Keychains` folder
  (`SealTests.swift` makes a home for it); elsewhere macOS is less strict.
  Tests use `ScriptedSeal` (`host.fakeSeal(locked:)`; in E2E `CONDU_SEAL=locked`
  and the `service` command `seal`), and `SealTests.swift` runs the real one
  on a Keychain file of its own.
- A request is never made on the main thread: `URLNet` refuses one and gives
  nil. Take the adapters (`net`, `work`, `desktop`) on the main thread first
  and carry them into the background: the `Services` dictionary has no lock.
- `FakeHost` gives every drawing test `NoNet`, a `MemoryDesktop` and
  `Work.inline` (slow work runs on the spot), so no test reaches the internet
  or the real desktop by accident. With `--e2e` the app gets the same: the
  stub named by `CONDU_NET` or nothing, and a remembered desktop.
- A followed calendar's link is a secret. It is sealed before it is written
  (`calendars.json`) and never goes into the log, a pop-up, `debugState()` or
  a test's output; `Net` never logs an address at all.
- `p.measure` measures one line unless told otherwise; for text that may wrap
  give it `lines:` (and the `width:` it has).
- The Wallpapers tab holds the cards of the section on view in memory, and
  drops them when the section changes and when the tab closes; they are read
  again from `wallpapers/small/`.
- macOS changes the desktop picture of the Space in front only, and does not
  tell an app what other Spaces show or when the user changes the picture.
  That is why the 12 newest pictures are kept and why the "wallpaper" theme
  looks again only at set moments.
- A tab that is live while the island is closed and is not Music (the timer)
  keeps the closed island at the "collapsed" size; only Music gets the wider
  one with room for a title, and only with `[island] music_title = true`
  (off by default; `music_line = true` keeps the thin line instead). On a
  notch the title is not drawn even then: the cover is in the left ear, the
  bars in the right. `docs/pictures/music-closed.png` shows the wider size.
- **Something drawn in the closed island moves only while the island does.**
  What must go on moving is a layer with a repeating animation, not a timer:
  `p.rhythm(in:)` and `RhythmBars`. It is taken away when the island opens,
  hides or the song stops, and "Reduce motion" keeps it still. Its layer is
  above the canvas by `zPosition`, which `CALayer.render(in:)` ignores: a
  picture made that way lacks the bars though the screen has them.
- `SVGIcon` reads paths, circles and rectangles filled with a colour or a
  gradient, and nothing else. A new file in `Resources/brands` that uses more
  of SVG has to be simplified; `everyBrandPictureThatComesWithTheAppIsRead`
  tells.
- An app in Search is found by the name macOS shows in the user's language
  and by its file's name; test both.
- The source project is a read-only reference; it is not built and not run. No
  code or layout is taken from other notch apps.

- macOS says "done" at once when a desktop picture is put up and goes on
  reporting the old one for a moment (about 0.13 s). Never read the desktop
  back right after a change: wait with `WallDesk.settled`. A fake that
  answers faster than the real thing hides this, so `MemoryDesktop` has `lag`.
- **A feature that needs a macOS permission never asks for it on its own.**
  It does nothing that brings up macOS' question until the user has done the
  thing the question belongs to (pressed "Allow…" or a player's button in the
  Music tab, pressed the Dark mode tile, opened the Bluetooth list, pressed "Allow…" in the Wi-Fi list,
  switched notifications on), and without the permission it shows what it
  can and says how to allow the rest, with a button that opens the page of
  System Settings. Accessibility is only looked at (`AXIsProcessTrusted()`),
  never requested. **Opening a tab is not the user's yes:** the island opens on
  the tab used last, so resting the pointer on it would bring up the question.
  **Never remember that a permission was given:** macOS ties it to the build,
  and after a rebuild the remembered "yes" makes it ask at the start. Look it
  up each time with a call that doesn't ask (`Permission`:
  `MusicSource.permission`, `BluetoothSource.permission`) and let macOS ask
  only from a click (`MusicSource.request`, in `work.run`, because it waits).
  `ScriptedMusic.surprises` and `ScriptedControls.bluetoothQuestions` count in
  tests how often macOS would have asked; the first must stay 0. Only
  `{"bluetooth": true}` (the list was used) is kept, in `controls.json`.
- With `--e2e` every adapter of Phase 4 is a scripted one
  (`AppServices.adapters`): `ScriptedUsage`, `ScriptedProcesses`,
  `ScriptedNotices`, `ScriptedMusic` and, through
  `services.scriptControls()`, `ScriptedControls` for sound, Wi-Fi,
  Bluetooth, the battery, light and dark and the keys. No end-to-end test
  reads which app is in front, what runs or what Notification Centre holds,
  asks a player, reads or touches a switch, or takes a key. The `service`
  control command tells them what to answer (`usage`, `processes`,
  `notices`, `music`, `controls`).
- AppleScript (`NSAppleScript`) runs on the main thread, as Apple requires,
  so every script has a timeout written into it (2 seconds for Music and
  Spotify, 3 for System Events), and nothing is said to a player that is not
  running: `tell` would start it. macOS' error -1743 means "not allowed"
  (Automation); the tab then says how to allow it.
- A notice other apps send (`DistributedNotificationCenter`) is listened to
  with `suspensionBehavior: .deliverImmediately` and the selector form of
  `addObserver`. The block form has no such choice, and macOS holds its notices
  back once the app has been in front and no longer is, which for Condu means
  from the first time its Settings were opened. A test that never brings the
  app to the front does not see it; `centre.suspended = true` does the same.
- `[notifications] system` is false by default (it was true before Phase 4):
  the first read of Notification Centre is what touches a file macOS guards,
  and reading needs Full Disk Access, which only the user can give. The tab
  offers a "Switch on" button instead.
- The Notification Centre database has no documented layout. `MacNotices`
  opens it read-only and reads it the way earlier macOS versions laid it
  out; when a query does not fit it says `.unreadable` and the tab says so.
  Do not add guesses. Nothing read from it goes to disk, to the log or into
  `debugState()`.
- A word popup (`Popup.Kind.word`) has room for one word and shows its
  **title** only: the title is the state ("Muted", "On", "64%"), the body
  names the thing ("Microphone", "Caps Lock") and is not drawn.
- `IslandController.said` is posted for Condu's own popups that must be seen
  (a message with `canWait`); the Notifications tab keeps those under
  "Condu". `ControlsPanel.usedBluetooth` is posted when the Bluetooth list
  was used for the first time; `SystemPopups` starts listening to Bluetooth
  then.
- `SystemPopups` listens to a source only while its popup is switched on,
  and looks for the Accessibility permission when it starts, when the Mac
  wakes, when the settings change, and every three seconds for five minutes
  after the user pressed the Settings button that opens that page
  (`SystemPopups.expectTrust`). It is never asked for.
- `Rect.cutLeft`, `cutRight`, `cutTop` and `cutBottom` all give back (the
  piece cut off, the rest), in that order: `cutBottom(28)` gives the bottom
  28 points first, `cutRight(44)` the right 44 first.
- The Task Manager has no graphics processor tile on purpose: macOS
  documents no call for it (rule 2). The same goes for a Bluetooth device's
  battery, for switching Bluetooth, Night Shift and Focus, and for the
  brightness.

## Status

Version 0.1.0, not released. Phase 0 (Foundation), Phase 1 (Island shell),
Phase 2 (Local tabs), Phase 3 (Network) and Phase 4 (System tabs) are
finished; Phase 5 (Tools) is next and has not been started. All 15 tabs are
in the tab row. Fourteen are real: Music (with synced lyrics), Search, AI,
Calendar (reminders and calendars followed by their link), Todo, Notes,
Widgets (weather, drives and a timer), Wallpapers, File shelf, Task Manager,
Screen time, Clipboard, Notifications and Quick Controls. The one left is a
`ComingPanel`: Tools (screenshots, converting files). `SystemPopups` shows
the Mac's own changes in the island (volume, microphone, charger, Wi-Fi,
Bluetooth, Caps Lock, the volume keys). `theme = "wallpaper"` takes its
colours from the desktop's picture.

The app contains network code (`Net`). Nothing is asked of the internet
until the user does one of these: pastes a calendar's link, types a place for
the weather, opens the Wallpapers tab (or switches "a new wallpaper every day"
on), switches lyrics on (`lrclib.net`), or uses the Music tab while Spotify
plays (the cover, from Spotify's own picture hosts). The app starts no
process. The permissions it can use, all optional and none asked for on its
own: Automation (Music, Spotify, System Events), Accessibility (the volume
keys, Caps Lock), Full Disk Access (Notifications), Location (Wi-Fi names),
Bluetooth. The phases and their gates: [docs/ROADMAP.md](docs/ROADMAP.md).

At the Phase 4 gate (2026-12-17): `make test` 395 tests in 63 suites,
`make shots` 109 tests in 25 suites and `make e2e` 46 tests in 6 suites
passed; none waiting for a permission, because every path behind a
permission is driven with a scripted adapter. Size: 2,913 KB in files,
2,992 KB on disk; arm64 only, macOS 11.0 and later, 43 public libraries;
nothing forbidden found. Seven tests are skipped unless asked for: six in
`make test` (four that ask the real services, one that changes the real
desktop, one that moves the real volume) and one in `make e2e` (the real
services asked by the real app). `CONDU_LIVE_AUDIO=1` was run by hand that
day and passed (the volume went from 31% to 33% and back, and Core Audio's
listener fired); the other six were last run earlier the same day, in
Phase 3, and not again.

What is not proven: the app has only been run on a MacBook Air M2 (Mac14,2),
macOS 26.3.1. macOS 11–15, Macs without a notch and external screens are
covered only by compile-time checks, `check-compat.sh` and placement tests
with fixed data.

Of Phase 4, the following was only driven with scripted adapters and drawing
tests, never against the real thing, because it needs a permission only the
user can give or would change the user's Mac: asking Apple's Music by
AppleScript, and whether its notices still carry the fields expected on this
macOS (Spotify was tried by hand on 2026-12-17: the cover, the running time
and the buttons work; seeking was not tried);
switching dark mode through System Events; the volume keys and Caps Lock
through the event tap; reading the real Notification Centre database (its
layout on macOS 26 was not seen; the reader follows the layout known from
earlier versions and says "can't read" otherwise); IOBluetooth (the list,
connecting, disconnecting); CoreWLAN's scan and power switch, and Wi-Fi names
with Location; really ending an app from the Task Manager. What was run
against the real Mac, read only: measuring processors, memory, disks, network
and processes; the calls that say which app is in front and how long nobody
touched the Mac; reading the volume, the outputs, the microphone, the
battery, Wi-Fi power and light or dark; and moving the real volume a quarter
step and back.

As before: the tabs have been driven through the control socket, not by
hand: dragging out of the shelf and the clipboard list into another app,
dropping files from Finder, and the ⌥Space key itself have not been tried with
a real mouse and keyboard. Putting a picture on the real desktop was done by
hand in the app and by the one live test, but what came back each time was an
ordinary picture file: "Yours" with a dynamic or aerial system wallpaper (the
test Mac's own is an aerial one) has not been tried. Sealing a calendar's link
with the login Keychain, "Unlock…" and "Always Allow" were done by hand and
work; "Deny" in macOS' window was only tried with a stand-in.
Real Outlook and Todoist links have not been tried; a public Google calendar
was read. The picture services belong to other people and can change.
Memory and processor use have not been measured, except what the bars of a
song cost (`docs/footprint.md`); one look at a normal start
of the built app (12 seconds, a temporary data folder) showed no network
connection and about 50 MB of memory, which is an observation, not a
measurement.
