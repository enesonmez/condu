# Roadmap

Condu is being written in seven phases. A phase does not count as finished,
and the next one does not start, until it has passed the gate below. This page
is updated at the end of every phase; the status is as of the commit that closes
Phase 5.

## The phase gate

A phase closes when all of these hold:

1. `make test` is green (unit and drawing tests).
2. `make e2e` is green (the real app, with a temporary data folder). A test
   that cannot run because it needs a permission is written down as "waiting
   for permission", not counted as passed.
3. `make gates` is clean: the bundle is ≤ 10 MB (10 240 KB), `minos 11.0` and
   arm64 only, no link to a private framework, and the forbidden API scan is
   empty.
4. `README.md` describes what works as of that phase; the other documents are
   up to date.
5. A local commit was made. Nothing is pushed anywhere.

## Status in brief

| Phase | Name | Status |
|---|---|---|
| 0 | Foundation | finished |
| 1 | Island shell | finished |
| 2 | Local tabs | finished |
| 3 | Network | finished |
| 4 | System tabs | finished |
| 5 | Tools | finished |
| 6 | Completion | next, not started |

## Phase 0: Foundation (finished)

The project skeleton (`Package.swift`, `Makefile`, scripts) and the basics of
`ConduCore`: reading `config.toml` and single-key editing, `Kept` (atomic
JSON), `FileGate` (the only write gate), translation (`I18n`, 11 language
files), themes, and the three gate scripts (`check-size.sh`,
`check-compat.sh`, `check-forbidden.sh`).

What was left out: the plan put the first version of the document set in this
phase; the documents were written during Phase 2.

## Phase 1: Island shell (finished)

Placement (screens with a notch, without one, and external ones; the
measurements are read from the screen at run time), the island window, the
spring animation, the visibility rules (full screen, lock, pause), `Painter`
and hit regions, the tab row with 15 tabs, text fields, 11 themes, the pop-up
queue, the menu bar icon, the skeleton of the Settings window, the `--e2e`
control socket and the E2E groundwork (15 scenarios).

Left for later from this phase: the theme that takes its colours from the
wallpaper (done in Phase 3), translations of the
texts that are specific to Condu (Phase 6), testing start at login (Phase 6).

## Phase 2: Local tabs (finished)

The tabs that need only this Mac and do not go online. Eight of the fifteen
tabs are real now; the other seven show the placeholder.

| Tab | What it has |
|---|---|
| Notes | notes saved by themselves |
| Todo | tasks, with dates read from the words |
| Calendar + reminders | month view; reminders said by the island, also after being missed |
| Search (⌥Space) | apps, System Settings pages, files by name, sums, the last 10 opened |
| AI | 14 assistants and the user's own apps and sites |
| File shelf | files dropped on the island, dragged out as a copy or a move |
| Clipboard | history of text, links, pictures and files; private copies skipped, or sealed |
| Widgets | drives and a timer that goes on while the island is closed |

The gate, as measured on the MacBook Air M2 (Mac14,2), macOS 26.3.1:

- [x] `make test`: 194 tests in 34 suites passed (unit and drawing).
- [x] `make shots`: 52 tests in 11 suites; the pictures were looked at.
- [x] `make e2e`: 30 tests in 3 suites passed (15 shell, 6 Notes/Todo/Calendar,
      9 for the five newer tabs). None skipped, none waiting for a permission.
- [x] `make gates`: size 2,049 KB in files, 2,128 KB on disk (limit 10,240);
      arm64 only, macOS 11.0 and later, 38 public libraries; forbidden-API
      scan: nothing found.
- [x] README and the other documents describe this state; `make pictures`
      filled `docs/pictures/`.
- [x] Local commit "Phase 2: local tabs"; nothing pushed.

The extra conditions of this phase: notes, tasks, reminders, the shelf, the
clipboard history and a running timer survive a restart; the reminder and the
timer pop-ups are tested by moving the clock forward; the clipboard tests
watch a clipboard of their own, so the user's is neither read nor changed; the
shelf only keeps where files are and does not touch the files; file search is
switched off in the end-to-end tests, so no file name of the user's is read.

Left for later from this phase:

- Trying by hand what the control socket cannot do for real: dragging out of
  the shelf and the clipboard list into another app, dropping files from
  Finder onto the island, pressing ⌥Space itself. The tests' copy of the app
  does not register the key.
- The weather tile of the Widgets tab (done in Phase 3).
- Translations of the new texts (Phase 6).
- Memory and processor measurements (Phase 6).

## Phase 3: Network (finished)

The things that come from the internet. Nine of the fifteen tabs are real
now; the other six show the placeholder. The app contains network code from
this phase on; nothing is asked until the user pastes a calendar's link, types
a place for the weather, or opens the Wallpapers tab (or switches "a new
wallpaper every day" on).

| Feature | What it has |
|---|---|
| Calendars followed by link | in the Calendar tab: Google, Outlook and Todoist by their secret link, at most 8, read only; repeating events, moved and cancelled ones, time zones; a note ten minutes before an event; the link kept sealed |
| Wallpapers (new tab) | nine sections from Wallhaven, Bing and Picsum; a picture cut to the screen and put on every screen; the user's own one click away; a new one every day if asked |
| Weather | a tile in the Widgets tab, from Open-Meteo, once a place is typed |
| `theme = "wallpaper"` | the island's colours from the desktop's picture |
| Lyrics | fetching from LRCLIB and reading the timed lines are built and tested; they appear in Phase 4, together with the Music tab |
| `Net` | one adapter for every request: no cookies, no cache, https only, size limits |

The gate, as measured on the MacBook Air M2 (Mac14,2), macOS 26.3.1, on
2026-12-17:

- [x] `make test`: 324 tests in 51 suites passed (unit and drawing). 5 of
      them are skipped unless asked for: 4 that ask the real services, 1 that
      changes the real desktop.
- [x] `make shots`: 80 tests in 18 suites (the same 5 skipped); the pictures
      were looked at, usual and narrowest width, light theme and Turkish.
- [x] `make e2e`: 39 tests in 4 suites passed (15 shell, 6 Notes/Todo/Calendar,
      9 for the five tabs of Phase 2, 9 for this phase). 1 skipped unless
      asked for (the real services asked by the real app). None waiting for a
      permission.
- [x] `make gates`: size 2,446 KB in files, 2,524 KB on disk (limit 10,240);
      arm64 only, macOS 11.0 and later, 39 public libraries; forbidden-API
      scan: nothing found.
- [x] README and the other documents describe this state; `make pictures`
      filled `docs/pictures/` (16 files).
- [x] The local commit that closes the phase is the one this page is part
      of; nothing pushed.

The skipped tests, one by one:

- Run once by hand with `CONDU_LIVE_NET=1` on that day, all passed: Open-Meteo
  for "London" and for a made-up name; all nine wallpaper sections gave at
  least 8 pictures and a card each, and one full picture from each of the
  three services was cut to 2940×1912; LRCLIB for one well-known song; a
  public Google holiday calendar; and, end to end, the built app asking
  Open-Meteo and Bing itself (its desktop was the remembered one).
- **Not run:** `CONDU_LIVE_DESKTOP=1`, the one test that puts a picture on the
  real desktop and the user's own back. The test Mac's desktop shows a system
  picture that may be a dynamic one, and whether that comes back exactly
  through the public API is not known; it was not risked.
- **After the gate, the same day:** trying the app by hand showed that macOS
  reports a new desktop picture a moment late, so the tab called a change
  that had worked a failure. That is fixed (see the CHANGELOG), the tests are
  now 327 in 51 suites, and `CONDU_LIVE_DESKTOP=1` was then run once and
  passed, with an ordinary picture file on the desktop. "Yours" with a
  dynamic or aerial wallpaper remains untried.

The extra conditions of this phase: the tests' copy of the app never reaches
the internet (its requests go to a stub server on 127.0.0.1, or nowhere) and
never changes the real desktop (it gets one that is only remembered); every
host the app asks is in the tables in the README, [PRIVACY.md](../PRIVACY.md)
and [SECURITY.md](../SECURITY.md); a calendar's link is sealed on disk and
never logged; the repeat rules were checked against 16 of RFC 5545's own
examples, the source project's cases, and 4,000 made-up rules compared with a
second, slow calculation.

Left for later from this phase:

- Putting a picture on a real desktop and the user's own back
  (`CONDU_LIVE_DESKTOP=1`, or by hand).
- Showing the lyrics (done in Phase 4, in the Music tab).
- Trying real Outlook and Todoist links, and the Keychain path of the sealing
  key.
- Trying the new tabs by hand; they were driven through the control socket.
- Translations of the six new texts (Phase 6).

## Phase 4: System tabs (finished)

The tabs that talk to macOS. Fourteen of the fifteen tabs were real at the end
of this phase; only Tools showed the placeholder (it is real since Phase 5).
Everything here uses public APIs only, starts no process (Phase 5 starts two
kinds, see below), and needs no administrator. Every macOS permission is optional and
none is asked for on the app's own initiative: a feature without its
permission shows what it can and says how to allow the rest.

| Feature | What it has |
|---|---|
| Music (new tab) | what plays in Apple's Music or Spotify: cover, title, artist, a seek line, previous / play-pause / next, the player's volume; the closed island shows it while it plays; the lyrics fetched since Phase 3, if switched on. From the players' own notices (no permission) and AppleScript (Automation) |
| Quick Controls (new tab) | eight tiles (Wi-Fi and Bluetooth with their lists, dark mode, microphone; Night Shift, Focus, Display and Battery open System Settings), the volume and the sound outputs |
| Popups from the Mac | volume and mute, microphone, charger, Caps Lock, Wi-Fi, a Bluetooth device; with Accessibility the volume keys are answered by Condu, so macOS' own popup stays away |
| Task Manager (new tab) | four graphs, the apps that use the most, a find box; ending one of the user's own Dock apps: asked first, quit politely first, forced only after a second yes |
| Screen time (new tab) | how long each app was in front and behind, today, on a day, over 7 days; names and milliseconds, kept 14 days |
| Notifications (new tab) | what Notification Centre holds, read only (Full Disk Access), off until switched on; Condu's own reminders and timers listed too |

The gate, as measured on the MacBook Air M2 (Mac14,2), macOS 26.3.1, on
2026-12-17:

- [x] `make test`: 395 tests in 63 suites passed (unit and drawing). 6 of
      them are skipped unless asked for: 4 that ask the real services, 1 that
      changes the real desktop, 1 that moves the real volume.
- [x] `make shots`: 109 tests in 25 suites (the same 6 skipped); the pictures
      were looked at, usual and narrowest width, light theme and Turkish.
- [x] `make e2e`: 46 tests in 6 suites passed (15 shell, 6 Notes/Todo/Calendar,
      9 for the five tabs of Phase 2, 9 for Phase 3, 7 for this phase). 1
      skipped unless asked for (the real services asked by the real app). None
      waiting for a permission: every path behind a permission is driven with
      a scripted adapter, which is also why it is listed as not proven below.
- [x] `make gates`: size 2,913 KB in files, 2,992 KB on disk (limit 10,240);
      arm64 only, macOS 11.0 and later, 43 public libraries; forbidden-API
      scan: nothing found.
- [x] README and the other documents describe this state; `make pictures`
      filled `docs/pictures/` (23 files).
- [x] The local commit that closes the phase is the one this page is part
      of (an earlier local commit holds three of the tabs); nothing pushed.

The skipped tests, one by one:

- Run by hand that day with `CONDU_LIVE_AUDIO=1`, passed: the real volume
  moved from 31% to 33% and back (a quarter of a key's step), and Core Audio's
  listener fired. Mute and the output in use were left alone.
- **Not run again:** the four `CONDU_LIVE_NET=1` tests, the end-to-end one
  with the real services, and `CONDU_LIVE_DESKTOP=1`. All six were last run
  earlier the same day, in Phase 3.

Read from the real Mac on every `make test`, read only, looking at counts and
never printing or keeping what was read: the Mac is measured twice
(processors, memory, disks, network, processes); the calls that say which app
is in front and how long nobody touched the Mac answer; the sound devices,
the battery, Wi-Fi power and light or dark are read. The reader of
Notification Centre is run against a database the test makes itself.

**Not proven in this phase.** The following was only driven with scripted
adapters and drawing tests, never against the real thing, because it needs a
permission only the user can give or would change the user's Mac:

- Asking Apple's Music by AppleScript (Automation), and whether its notices
  still carry the fields expected on this macOS. (Spotify was tried by hand
  after the phase closed: the cover, the running time and the buttons work;
  seeking was not tried.)
- Switching dark mode through System Events (Automation).
- The volume keys and Caps Lock through the event tap (Accessibility).
- Reading the real Notification Centre database (Full Disk Access). Its
  layout is macOS' own and undocumented, and on macOS 26 it was not seen: the
  reader follows the layout known from earlier versions and says "can't read"
  otherwise.
- IOBluetooth: the device list, connecting, disconnecting. CoreWLAN's scan
  and power switch; Wi-Fi names with Location.
- Really ending an app from the Task Manager.

The extra conditions of this phase: Wi-Fi, Bluetooth and dark mode are never
really changed in tests, no player is asked, no key is taken, no app is ended
and Notification Centre is never read; with `--e2e` each of these is a
scripted adapter that the test tells what to answer. The one test that moves
the real volume runs only when asked for and puts it back. No test was left
"waiting for permission", because none needs one; what that leaves unproven
is the list above.

Not built, with the reason (the first was in the plan for this phase):

- **Brightness steps and a brightness popup.** macOS has no public way to
  read or set the level; the Display tile opens System Settings and the
  brightness keys are left to macOS.
- **A graphics processor tile** in the Task Manager: macOS documents no call
  for it.
- **Switching Bluetooth itself, Night Shift and Focus:** no public way; the
  tiles open their page of System Settings.
- **Joining a Wi-Fi network** from the list: it needs the network's password;
  "More Wi-Fi settings" opens macOS' own page.
- **What plays in a browser:** macOS has no public way to ask.
- **A Bluetooth device's battery:** no public way.

Left for later from this phase:

- Trying everything in "Not proven" by hand, on a Mac where the permissions
  are given; the checklist is in [TEST-PLANI.md](TEST-PLANI.md) (in Turkish).
- Translations of the 32 new texts (Phase 6).
- Memory and processor measurements (Phase 6). Screen time looks at the Mac
  every 15 seconds and the Task Manager measures once a second while open;
  what that costs has not been measured.

## Phase 5: Tools (finished)

The last tab. All fifteen tabs are real now. Public APIs only and no
administrator, as before. What is new is that the app can **start a program**,
and only two, through one file (`Sources/ConduKit/System/Run.swift`, a list
that is an enum, see [ADR 0008](adr/0008-surec-baslatma-ve-sonuc-teslimi.md)):
macOS' own `screencapture` when the user takes a screenshot, and LibreOffice's
`soffice` when the user converts a spreadsheet or a presentation (or a PDF into
Word) and has LibreOffice in `/Applications`. At the start and at rest it
starts none. Every macOS permission is still optional and none is asked for on
the app's own initiative.

| Feature | What it has |
|---|---|
| Tools (new tab): screenshots | **Area** (macOS' own picker), **Screen** (the display the island is on) and the screenshot key (⌃⇧4, registered only while the tab is switched on); taken by macOS' own tool, Condu never reads the screen; saved in `Pictures/Screenshots` (or `[screenshots] folder`), optionally also on the clipboard; the last two shown, openable and draggable |
| Screen Recording | looked up without asking before each picture; macOS' question only from the user's click or key; nothing remembered; without it a tile that says how to allow it |
| Tools: convert files | files by a drop (while the tab is in front) or macOS' file window; pictures, sound, video, documents and PDFs with macOS' own frameworks; spreadsheets and presentations (and PDF into Word) only with LibreOffice; the new file beside the original under a free name, nothing overwritten; another folder offered when that one can't be written to |
| `FileGate.workFolder` and `deliver` | every result is made in a work folder of Condu's own and handed over in one step of the system's that cannot replace a file |
| `Run.swift` | the one place a program is started: full path, arguments as a list, no shell, a small environment, a time limit, ended on a timeout or a stop, refused on the main thread |
| Settings, Tools | the screenshot key (moved from Search), the folder, "Copy each screenshot", "Play the camera sound" |

The gate, as measured on the MacBook Air M2 (Mac14,2), macOS 26.3.1, on
2026-12-18:

- [x] `make test`: 577 tests in 89 suites passed (unit and drawing). 7 of
      them are skipped unless asked for: 4 that ask the real services, 1 that
      changes the real desktop, 1 that moves the real volume, 1 that takes a
      tiny screenshot.
- [x] `make shots`: 213 tests in 43 suites (the same 7 skipped); the pictures
      of the Tools tab were looked at, usual and narrowest width, in English
      and in Turkish.
- [x] `make e2e`: 54 tests in 7 suites passed (the 46 of the Phase 4 gate,
      the 3 added by the fixes after it, and 5 new ones for this phase). 1 skipped unless asked for (the real services asked by the real
      app). None waiting for a permission: every path behind a permission is
      driven with a scripted adapter, which is also why it is listed as not
      proven below.
- [x] `make gates`: size 3,243 KB in files, 3,320 KB on disk (limit 10,240);
      the executable is 2,438,208 bytes (2,102,624 at the Phase 4 gate);
      arm64 only, macOS 11.0 and later, 50 public libraries (the five new
      ones are Swift's layers for AVFoundation and PDFKit, part of macOS);
      forbidden-API scan: nothing found, with two new rules (low-level file
      calls outside `FileGate.swift`; a framework that writes a file outside
      the converter).
- [x] README and the other documents describe this state; `make pictures`
      filled `docs/pictures/` (24 files; new: `tools.png`).
- [x] The local commit that closes the phase is the one this page is part
      of (the work is the commits `cea4939` to `0c8bf91`); nothing pushed.

The skipped tests, one by one:

- Run by hand that day with `CONDU_LIVE_SCREEN=1`, passed: the real
  `screencapture`, through the real runner, took an 8 × 8 point square at the
  top left corner of the screen (a 16 × 16 pixel PNG) and the picture was
  deleted.
- **Not run again:** the volume one (last on 2026-12-17, in Phase 4), the four
  `CONDU_LIVE_NET=1` tests, the end-to-end one with the real services, and
  `CONDU_LIVE_DESKTOP=1` (last in Phase 3).

A look at the built app run normally for 10 seconds with a temporary data
folder: no program started by it, no network connection, about 54 MB of
memory, 0% processor. An observation, not a measurement.

**Not proven in this phase.** The following was only driven with scripted
adapters and drawing tests, or needs something the test Mac does not have:

- ~~The real Screen Recording flow for Condu itself, and macOS' real picker
  (`screencapture -i`) started by Condu.~~ Tried by hand on 2026-12-19, after
  the phase had closed: macOS' question, the permission, the restart, an area
  picked, and other apps in the picture all work.
- A window picked with Space, leaving the picker with Esc, whether 0.4 s is
  always enough for the island to be out of the picture, and the whole screen
  with more than one display (`-D`).
- The screenshot key itself (keys are not registered with `--e2e`), macOS'
  file window, dropping files from Finder and dragging a screenshot out with a
  real mouse.
- LibreOffice: it is not installed on the test Mac and the real program was
  never run. Only Condu's side is proven, with a stand-in that plays
  LibreOffice.
- Real-world files. The conversions were proven with files the tests make
  themselves (small pictures, a one-second film, a half-second tone, short
  documents and PDFs); a camera's HEIC, a long film, a large PDF and a `.doc`
  from Word were not tried. A Mac that can't write HEIC was not tried either.
- macOS' question whether Condu may use Desktop, Documents or Downloads when a
  result is put beside an original there was not seen.

The extra conditions of this phase: no end-to-end test starts a program (the
app gets a scripted runner, and the `service` command `runner` reports what
was asked: nothing); the tests' copy of the app converts made-up pictures for
real, with the real converter, and saves its screenshots in its own data
folder; nothing is overwritten (tested for a name that is taken, for one that
is taken between the check and the move, and for names that try to leave the
folder); system places and the Library are refused whoever picked them; the
Screen Recording question is never asked from opening the tab.

Not built, with the reason:

- **MP3.** macOS has no MP3 encoder; the chip is shown dimmed. (M4A, WAV and
  FLAC are offered.)
- **Our own area picker or a read of the screen** (ScreenCaptureKit and the
  like): macOS' own tool does it, with no code of ours that sees the screen.
- **HTML and web archives as input:** their reader could load things from the
  internet.
- **Spreadsheets and presentations without LibreOffice:** macOS has no reader
  for them and nothing is bundled.

Left for later from this phase:

- Trying everything in "Not proven" by hand, on a Mac where the permission is
  given and with LibreOffice installed; the checklist is in
  [TEST-PLANI.md](TEST-PLANI.md) (in Turkish).
- Translations of the 15 new texts (Phase 6).
- Memory and processor measurements (Phase 6).

## Phase 6: Completion

- All the settings pages, and the translation of the texts specific to Condu
  into the 11 languages; a test that every key in the code is in the language
  files.
- Testing start at login (off by default).
- The update check (off by default; the flow stays off until an address is
  set).
- Packaging (`scripts/package.sh`: `.zip`, `.dmg`).
- Measuring the footprint (`scripts/measure.sh` → [footprint.md](footprint.md)).
- The write fence: the app is run end to end under `sandbox-exec`, so that it
  cannot write outside the data folder (and the folders the tests themselves
  make, where the converter puts its results). If the tool is missing, the test
  counts as "skipped", not "passed".
- A 60-second endurance scenario and a last pass over the documents.

## Out of scope

The following will not be done; the reasons are in [ANALIZ.md](ANALIZ.md) and
[adr/](adr/) (both in Turkish):

- Changing or hiding the Dock ([ADR 0003](adr/0003-dock-yok.md)).
- Private frameworks, administrator rights, a privileged helper,
  `defaults write` ([ADR 0002](adr/0002-yalnizca-public-api.md)).
- Support for Intel Macs (arm64 only).

## Ideas for after 1.0

None of these is planned; they are only notes.

- Reading reminder sentences in languages other than English.
- Really running on macOS 11–15 in a virtual machine and recording the results
  in the checklist in [TEST-PLANI.md](TEST-PLANI.md) (in Turkish).
- Real measurements on a Mac without a notch and on an external screen.
- A Developer ID signature and notarisation (today an ad hoc signature is
  used).
