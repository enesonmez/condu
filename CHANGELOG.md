# Changelog

This file follows the [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
layout; version numbers follow [Semantic Versioning](https://semver.org/). No
version has been released yet.

## [Unreleased]

The version number in the code is 0.1.0. Phases 0, 1, 2, 3 and 4 are
finished; Phase 5 (Tools) is next. Fourteen of the fifteen tabs work; the one
tab of the later phase, Tools, shows "Coming in a later version".

### Added: Phase 4, System tabs

At the phase gate (2026-12-17): `make test` 395 tests in 63 suites,
`make shots` 109 tests in 25 suites and `make e2e` 46 tests in 6 suites
passed, none waiting for a permission. Seven tests are skipped unless asked
for: four that ask the real services, one that changes the real desktop and
one that moves the real volume in `make test`, and one in `make e2e` where
the built app asks the real services. The volume one was run by hand that day
and passed; the other six were last run earlier the same day, in Phase 3.
2,913 KB in files (2,992 KB on disk) of the 10,240 KB allowed; arm64 only,
macOS 11.0 and later, 43 public libraries; the forbidden-API scan found
nothing.

Everything of this phase that talks to macOS stands behind an adapter, and
in the tests each adapter is a scripted one. So the tabs are tested, and what
needs a permission or would change the Mac is **not proven against the real
thing**; "Known gaps" lists it. No permission is asked for on the app's own
initiative, and no process is started: AppleScript runs inside the app.

- **Music** (new tab): what plays in Apple's Music or in Spotify, with the
  cover, title, artist, the player's name, a seek line with the time passed
  and the time left, previous, play or pause and next, and the player's own
  volume. While something plays the closed island shows the cover and three
  bars (on a screen without a notch also the title). Two public ways are
  used: the notice each player sends to every app when what plays changes
  (`com.apple.Music.playerInfo`, `com.spotify.client.PlaybackStateChanged`),
  which needs no permission, and AppleScript for the exact place in the song,
  the cover, the volume and the buttons, which needs macOS' Automation
  permission once per player. A player is asked only once the user has allowed
  it (see "Fixed"), and nothing is ever said to a player that is not running.
  Without the permission the tab shows what the notices say and has a button
  that opens System Settings; a button that cannot reach the player changes
  nothing on screen. `[music] player = "auto" | "music" | "spotify"`.
- **Synced lyrics have their place:** with `[music] lyrics = true` (off by
  default) the line being sung shows with the next one under it, from LRCLIB.
- Spotify's cover is fetched through `Net` from the address Spotify gives,
  only from its own picture hosts (`i.scdn.co`, `*.scdn.co`,
  `*.spotifycdn.com`), at most 3 MB. Music's cover comes from Music itself.
- **Quick Controls** (new tab): eight tiles. Wi-Fi opens the networks in
  range (each name once, the joined one first, "Secured" or "Open network",
  looked for every 8 seconds while the list is open) with the on/off switch
  in its header; Bluetooth opens the paired devices with Connect and
  Disconnect; Dark mode and Microphone are switches; Night Shift, Focus,
  Display and Battery (percent, "charging") open their page of System
  Settings, because macOS has no public way to switch them. A volume slider
  with mute and percent, and the sound outputs: a click makes one the output
  in use. Network names need the Location permission; without it the list
  says so and "Allow…" makes macOS ask. Bluetooth is not touched until its
  list is opened for the first time (`{"bluetooth": true}` in
  `controls.json`). Dark mode goes through System Events (Automation); if
  macOS says no, the tab says so. The Mac is read only while the tab is open.
- **Popups from the Mac** (`SystemPopups`): the volume and mute as a level,
  the microphone muted or on, the charger going in or out with the battery's
  percent, Caps Lock, a Wi-Fi network joined or left (`[popups] wifi`, off by
  default), a Bluetooth device connecting (and with `bluetooth_gone`
  disconnecting; only once the Bluetooth list was used). Each source is
  listened to only while its popup is switched on.
- **The volume keys:** with macOS' Accessibility permission and `[popups]
  take_volume_keys = true` (the default) Condu answers the volume and mute
  keys itself (a sixteenth per press, a quarter of that with ⇧⌥; louder takes
  mute away), so macOS' own popup does not show as well. Without the
  permission nothing is taken from macOS and the level still shows when it
  changes. The permission is only looked at, never asked for; Settings →
  Data & about has a button that opens the page. Caps Lock popups need the
  same permission. An output without a level of its own and the brightness
  keys are left to macOS.
- **Task Manager** (new tab): four graphs of the last 60 readings (CPU, RAM,
  DISK, NET) and the apps that use the most, an app with all its processes as
  one row, sorted by processor or memory (`[taskmgr] sort`, a click on the
  column's name), with a "Find an app" box. Measured once a second only while
  the tab is open, with Mach host statistics, libproc, I/O Kit's disk
  counters and the interfaces' byte counters; programs of other users are
  left out. There is no GPU tile: macOS documents no call for it.
- **Ending an app** from the Task Manager: only apps of the user's own that
  sit in the Dock, never Condu, Finder, the Dock, the login window or
  SystemUIServer, never a bare program. × asks "End / Cancel"; End asks the
  app to quit as its own Quit would (`NSRunningApplication.terminate()`); if
  it is still there after 3 seconds "Force end" is offered and needs one more
  click (`forceTerminate()`). No signals and no administrator rights.
- **Screen time** (new tab): how long each app was in front today, on a day
  or over the last 7 days (bars for the seven days), and how long it ran
  behind the others; at most 30 apps listed. Counted while the tab is
  switched on, with the island open or closed, from macOS' own notices (an
  app comes to the front, the Mac sleeps or wakes, the screen goes off) and
  a look every 15 seconds while the screen is on. A span over 40 seconds
  counts as sleep, and nobody is "there" after 2 minutes without keys or
  mouse unless something keeps the screen on. Kept for 14 days in
  `screentime.json`: names of apps, where each app is and milliseconds,
  written at most once a minute. The bin forgets everything, on the second
  click.
- **Notifications** (new tab): what Notification Centre holds, grouped by
  app, newest first, with a bell per app that mutes its popups
  (`[notifications] mute`), × to take one off the list and "Clear all" that
  asks once more. The centre's database is opened read-only and never
  changed; at most 200 records; read again when the file changes and when
  the tab is opened. Needs Full Disk Access, which only the user can give;
  without it, or when the file is not laid out as expected, the tab says so.
  New notifications pop up once (`[popups] notifications`), not those of
  muted apps and not what was already there; the closed island counts unread
  ones (up to 9). Condu's own reminders, event notes and ended timers are
  listed under "Condu". Nothing of a notification is written to disk or to
  the log.
- Adapters behind `host.services`: `music`, `audio`, `wifi`, `bluetooth`,
  `power`, `appearance`, `keys`, `processes`, `usage`, `notices`, each with a
  scripted twin for tests. Sources with several listeners give a token back
  from `watch`. `ScreenTime`, `TaskLogic`, `Notices`, `MusicLogic` and
  `ControlsLogic` in `ConduCore`.
- Tests: `SystemTabsTests` (unit, and drawing with scripted adapters),
  `SystemTabsE2E` and `MusicControlsE2E`. With `--e2e` every one of these
  adapters is scripted, and the `service` control command tells it what to
  answer. `CONDU_LIVE_AUDIO=1` runs the one test that moves the real volume
  by a quarter of a key's step and puts it back. On every `make test` the
  real Mac is read, read only: it is measured twice, the calls of Screen
  time answer, and the sound devices, battery, Wi-Fi power and light or dark
  are read; `MacNotices` is run against a database the test makes itself.
  `FakeHost` now keeps the config text it was started with when a tab sets
  one more key.
- 32 new texts in Turkish (the block at the end of `Resources/lang/tr.txt`).
- New pictures in `docs/pictures/`: `music.png`, `music-closed.png`,
  `controls.png`, `controls-wifi.png`, `taskmgr.png`, `screentime.png` and
  `notifications.png`.

### Changed

- **`[notifications] system` is now `false` by default** (it was `true`,
  while nothing read it). The Notifications tab offers "Show your Mac's
  notifications here?" with a "Switch on" button: reading the centre needs
  Full Disk Access, and nothing that leads to a permission starts by itself.
  A `config.toml` that says `system = true` keeps doing so.

### Fixed

- The three bars on the closed island moved for a second or two after the
  island closed and then stood still while the song went on (found by hand).
  They were only drawn while the island itself was moving. They are now layers
  with an animation that repeats, played by macOS, and go on for as long as the
  song does; Condu draws nothing for it. With macOS' "Reduce motion" they stand
  still. They go in fifteen small steps a second: moving them smoothly cost
  macOS' window server more than twice as much (docs/footprint.md, in Turkish).
- After this: `make test` 410 tests in 67 suites, `make shots` 124 in 29,
  `make e2e` 49 in 6, all passed; 2,959 KB in files.
- After "next" or "previous" (and when a song ended by itself) the Music tab
  and the closed island went on showing the song before, with its cover, until
  the tab was opened again (found by hand with Spotify). macOS holds back the
  notices other apps send from an app that was in front once and no longer is;
  opening Condu's Settings was enough. They are now taken at once, as are the
  two others Condu listens to (the accent colour, "open Settings" from a second
  start). And after "next" and "previous" the tab looks by itself, every half
  second for two seconds, so it does not depend on the notice; a player that
  is asked too early and still names the song before is asked again.
- After this: `make test` 407 tests in 66 suites, `make shots` 121 in 28,
  `make e2e` 48 in 6, all passed; 2,955 KB in files.
- macOS' question whether Condu may control Music or Spotify came up without
  the user having asked for anything (found by hand after Phase 4 closed). Two
  ways led there: the island opens on the tab used last, so resting the
  pointer on it "opened the Music tab"; and Condu remembered which players had
  been allowed, while macOS forgets that when the app is rebuilt, so the next
  song brought up the question with the island closed. Now the tab shows what
  the player's notices say, with an "Allow…" button, and macOS asks only when
  that or one of the player's buttons is pressed; a button is then carried out
  once the answer is yes. The question no longer holds up the island. Nothing
  about the players is remembered any more (`music.json` is gone, an old one
  is deleted).
- The Bluetooth question had the same fault: once the list had been used,
  macOS asked at the first start after every rebuild. Condu now leaves
  Bluetooth alone while macOS would have to ask, and the list waits for the
  answer, fills by itself, and says how to allow it after a no.
- After these: `make test` 405 tests in 66 suites, `make shots` 119 in 28,
  `make e2e` 48 in 6, all passed; 2,939 KB in files, 45 public libraries
  (CoreBluetooth is new: only its call that says where the permission stands).
  Six new texts, in Turkish; the other ten languages follow in Phase 6.
- After a rebuild macOS asked for the Keychain password as soon as Condu
  started, without a word about why, and called the key "Condu clipboard key"
  although a calendar wanted it (found by hand on the test Mac after Phase 4
  closed). macOS ties the key to the build that made it. Condu now reads the
  key without letting macOS ask; when it would have to, the Calendar tab has a
  badge and a card with an "Unlock…" button, and macOS asks only after that is
  pressed, after a calendar's link is pasted, or after a private copy is
  clicked. With private copies switched on the Clipboard tab says when they
  can't be kept. A new key is called "Condu key for calendar links and private
  copies"; one made earlier keeps its name. (The first version of this fix,
  `ea584be`, renamed it, and that alone made macOS ask at the start and at
  every opening of the tab. The test had missed it because macOS guards only
  the Keychains in `~/Library/Keychains` that closely; the test's own one now
  lies in such a folder.) Calendars that wait show in the list with
  a lock and can be removed there.
- Along with that: a pasted calendar whose link could not be sealed was
  followed until the next start and then gone. It is now refused, and the tab
  says why.
- After these two: `make test` 403 tests in 66 suites, `make shots` 117 in 28,
  `make e2e` 47 in 6, all passed; 2,933 KB in files. The nine new texts are in
  Turkish; the other ten languages follow in Phase 6.
- The Wallpapers tab said "macOS didn't take the picture" although the
  desktop had changed (found by hand on the test Mac, the day Phase 3 closed).
  macOS answers "done" at once when a picture is put up and goes on reporting
  the old one for a moment: about 0.13 s where it was measured. The tab read
  the desktop back immediately. It now waits until the desktop reports the
  new picture, looking every 0.05 s for at most 5 seconds (`WallDesk.settled`),
  for a picture going up and for the user's own coming back alike, and only
  then moves the ring, tidies old pictures and takes the island's colours.
  The remembered desktop of the tests can now report late too
  (`MemoryDesktop.lag`), which is how the tests would have caught it.
- With that fix the one test that changes the real desktop
  (`CONDU_LIVE_DESKTOP=1`) was run once and passed: the desktop reported the
  new picture at the second look, and the picture before it came back. The
  desktop showed an ordinary picture file at the time; "Yours" with a dynamic
  or aerial wallpaper is still untried.

### Added: Phase 3, Network

At the phase gate (2026-12-17): `make test` 324 tests in 51 suites and
`make e2e` 39 tests in 4 suites passed, none waiting for a permission. Six
tests are skipped unless asked for: four that ask the real services and one
that changes the real desktop in `make test`, and one in `make e2e` where the
built app asks the real services. The five that ask the real services were
run once by hand that day and passed; the one that changes the real desktop
was not run. 2,446 KB in files (2,524 KB on disk) of the 10,240 KB allowed;
arm64 only, macOS 11.0 and later, 39 public libraries; the forbidden-API scan
found nothing.

The app contains network code from here on. Nothing is asked of the internet
until the user pastes a calendar's link, types a place for the weather, or
opens the Wallpapers tab (or switches "a new wallpaper every day" on).

- **Calendars followed by their link**, in the Calendar tab: the list "Your
  calendars" (the calendar button beside the day's title, or Settings →
  Calendar → Your calendars → Manage…) with the steps for Google, Outlook and
  Todoist, a button that opens the service's settings page in the browser and
  "Paste link". `https://` and `webcal://` links of at most 2048 characters
  are taken; a link is checked in the background first and the tab says in
  words what it came to. At most 8 calendars, read only. Events from 62 days
  back to 400 days ahead are kept in memory and read again every 30 minutes
  and at the start; a calendar that stops answering keeps the events it had.
  A file over 10 MB is refused; at most 20,000 events a file and 1,000 times
  of one repeating event. The link is sealed (AES-GCM) and kept with the
  calendar's name and colour in `calendars.json`; it never goes into the log.
- Events show on their day in their calendar's colour, all-day ones first,
  mixed with reminders by time; up to three dots under a day in the month.
  Ten minutes before an event that is not all-day the island says so, once
  (`[calendar] event_reminders`, on by default).
- **Reading calendar files:** iCalendar with repeating events (RRULE: daily,
  weekly, monthly, yearly; INTERVAL, COUNT, UNTIL, WKST, BYDAY, BYMONTHDAY,
  BYYEARDAY, BYMONTH, BYSETPOS), EXDATE, moved occurrences (RECURRENCE-ID)
  and cancelled events. A rule that repeats more often than daily, or one
  that cannot be followed, shows the event once. Time zones come from macOS;
  the Windows names Outlook writes are turned into the usual ones by a table
  of 140 names. The repeat rules were checked against 16 of RFC 5545's own
  examples, the source project's cases, and 4,000 made-up rules compared with
  a second, slow calculation that asks the Mac's own calendar day by day.
- **Wallpapers** (new tab): nine sections as chips. Calm, Anime, Ghibli,
  Nature, Space, City and Minimal come from Wallhaven (only pictures marked
  safe for work, at least as large as the screen), Today from Bing's picture
  of the day and the days before it, Photos from Unsplash through Picsum. A
  click fetches the picture, cuts it from its middle to the largest screen's
  size in pixels, saves it as a JPEG under `wallpapers/` and puts it on every
  screen through `NSWorkspace`. Of several clicks made meanwhile the last one
  counts. Of the user's own wallpaper only the place of its file and how it
  was fitted are remembered (`wallpapers/kept.json`); the card "Yours" puts
  it back. Of the pictures Condu put up the 12 newest stay, and whatever a
  screen shows is never deleted. A full picture over 40 MB or a card over
  4 MB is refused, and so is anything that is not a JPEG or PNG.
- **A new wallpaper every day:** the round-arrow button in the tab, or
  Settings → Widgets (`[wallpapers] daily`, `section`). The day's first
  picture of that section goes up once a day, also with the island closed;
  the same picture is never put up twice.
- **Weather** tile in the Widgets tab, from Open-Meteo, once a place is typed
  (`[widgets] place`): the temperature now, the sky in words, "feels like",
  today's low and high and the next three days, with small drawn pictures of
  the sky. Asked when the tab is opened, at most every 30 minutes; after a
  failure again after 20 seconds. A click on the temperature switches °C and
  °F (`[widgets] unit`: `auto`, `celsius`, `fahrenheit`). `latitude` and
  `longitude` skip the lookup of the name. "No place by that name" and "The
  weather service didn't answer" are told apart. The Widgets tab now has
  three tiles; a narrow timer tile shows signs instead of words on its
  buttons.
- **`theme = "wallpaper"`** takes its colours from the desktop's picture: the
  hue there is most of gives a dark tint and a readable accent. The picture
  is looked at when Condu starts, when Condu changes it, when the Space
  changes and when the Mac wakes.
- **Synced lyrics, without a place to show them yet:** reading timed lines and
  asking LRCLIB (`Lyrics`, `LyricsSource`; only with `[music] lyrics = true`,
  off by default). Nothing calls this until the Music tab of Phase 4.
- `Net`: the one way the app goes online. A `URLSession` with no cookies, no
  cache on disk and no stored credentials; https only, redirects only to
  https; never a name or password; `User-Agent: Condu/0.1.0`; an answer
  larger than the caller's limit is refused; 20 seconds of patience; never on
  the main thread; the address is never logged. The rules are `NetRules` in
  `ConduCore`.
- `Work`: where slow work is done and how its result comes back; tests make
  it run on the spot. `Desktop` (`MacDesktop`, and `MemoryDesktop` for tests)
  and `PictureTools` (cutting a picture to a size, small cards, a picture's
  colours). `Painter.polygon`.
- Tests: `FeedsTests` and `NetLogicTests` (unit), `NetTabsTests` and
  `LiveTests` (drawing and adapters), `NetE2E` with `StubServer`, a small web
  server on 127.0.0.1 that stands in for the internet. With `--e2e` the app
  asks only that stub (`CONDU_NET`) or nothing at all, and its desktop is
  only remembered. `FakeHost` gives every drawing test no internet, a
  remembered desktop and slow work done on the spot. `CONDU_LIVE_NET=1` and
  `CONDU_LIVE_DESKTOP=1` run the tests against the real things.
- Six new texts in Turkish (the block at the end of `Resources/lang/tr.txt`).
- New pictures in `docs/pictures/`: `calendars.png` and `wallpapers.png`;
  `calendar.png` and `widgets.png` drawn anew.

### Changed

- The Settings button "Your calendars, Manage…", which did nothing before,
  opens the list in the Calendar tab.
- A narrow drives tile in the Widgets tab says only "… free".

### Added: Phase 2, Local tabs

At the phase gate: 194 unit and drawing tests and 30 end-to-end tests passed,
none skipped; 2,049 KB in files (2,128 KB on disk) of the 10,240 KB allowed;
arm64 only, macOS 11.0 and later; the forbidden-API scan found nothing.

- **Notes:** a list on the left, the open note on the right; what is typed is
  saved by itself (`notes.json`). An empty note is not kept; at most 100
  notes.
- **Todo:** a task line and a list. A day or a time in the words ("pay rent
  friday") becomes the task's date; an overdue task shows in red; finished
  ones fold under "3 done" and can be deleted together (`todos.json`, at most
  300 tasks).
- **Calendar and reminders:** a month view, the selected day, and a line that
  reads English sentences such as "call mum 6pm" (the rules were carried over
  from the source project as they are). When a reminder's time comes, the
  island says it once, open or closed; one that was missed while the app was
  not running is said the next time it starts. Those that were said stay in
  the calendar for another week (`reminders.json`, at most 200).
- **Search:** apps (by the name macOS shows in the user's language and by
  their file's name), pages of System Settings, files by name from the Mac's
  own index (the home folder without its Library; `[search] files = false`
  switches that off) and sums ("12*7+3"; Return copies the answer). With
  nothing typed, the last 10 things opened from it (`search.json`). Return
  opens, ⌘Return shows a file in Finder. "Search the web for …" opens the
  browser, only when picked.
- **⌥Space** opens Search from any app, with the keyboard in its field. It is
  registered with macOS' hot key service and needs no permission; `[search]
  hotkey` changes it, and an empty value switches it off. If macOS refuses
  the combination, the island says so once.
- **AI:** 14 assistants as tiles that open their site in the browser, with
  their logos; `[ai] show` picks which, `[[ai.apps]]` adds the user's own apps
  and sites; at most 21 tiles.
- **File shelf:** files dragged onto the island wait in the tab until they are
  dragged out again, as a copy or a move; a click shows a file in Finder. Only
  the paths are kept (`shelf.json`, at most 60).
- **Clipboard:** a history of copied text, links, pictures and files, to copy
  back, pin, search or drag out (`clipboard.json`, pictures in `clipboard/`).
  On by default (`[clipboard] enabled`); at most `max_items` (200) entries and
  `max_images_mb` (200) of pictures. What was on the clipboard before Condu
  started is not taken. What a password manager marks as private is not kept;
  with `keep_private = true` it is kept sealed (AES-GCM, the key in the login
  Keychain), shown as dots and never searched.
- **Widgets:** the mounted drives with how full they are (a click opens one in
  Finder; an eject button for those that can be ejected) and a timer from 1 to
  1440 minutes with presets of 5, 15, 25 and 45. The timer goes on while the
  island is closed, which shows the time left; it survives a restart
  (`timer.json`) and ends with the system sound "Glass" and a pop-up.
- A small SVG reader of our own for the logos in `Resources/brands`, because
  macOS 11 and 12 cannot read SVG.
- Files dragged over the island open the tab that takes them; a tab can name
  the field that gets the keyboard when it is opened.
- Shared helpers: `DateText` (day and month names by language), `Debounce`,
  `WallClock` (minutes of local time).
- `FileGate.writePrivate`: a file only the user may read (0600).
- Unit, drawing and end-to-end tests for all eight tabs. The end-to-end tests
  watch a clipboard of their own (`CONDU_PASTEBOARD`), never the user's.
- `make pictures` (`scripts/pictures.sh`): copies chosen drawing-test pictures
  into `docs/pictures/`; the README shows them.
- Turkish translations of the texts that are new in Condu (the block at the end
  of `Resources/lang/tr.txt`), and a drawing test that draws every built tab
  in Turkish at both widths.
- The island says so once when macOS refuses the Search key.
- The first set of documents.

### Fixed

Found by the tests while Phase 2 was written:

- SVG attributes with a digit in their name (`x1`, `x2`) were not read, so
  gradients in the logos came out flat.
- On a Mac whose language is not English, an app was found in Search only by
  its translated name, not by its file's name.
- Opening the Clipboard tab while the history was switched off still took the
  last copy.
- The Clipboard tab's chips did not fit the narrowest island in languages with
  longer words, and the last ones were left out. They now give up padding
  first, and "Pinned" is a pin.

### Added: Phase 0, Foundation

- The SwiftPM skeleton: `ConduCore` (pure logic), `ConduKit` (AppKit), `Condu`
  (`main.swift`) and three test targets. Deployment target macOS 11.0, arm64
  only, no third-party dependencies.
- The `Makefile` and scripts: `build-app.sh` (release build, ad hoc
  signature), `test.sh` (Swift Testing with the Command Line Tools), `e2e.sh`,
  `check-size.sh` (the 10 MB limit), `check-compat.sh` (`minos 11.0`, arm64,
  only macOS's own libraries), `check-forbidden.sh` (the scan for forbidden
  APIs and paths).
- `FileGate`: the only gate all of the app's file writes go through. It
  refuses every path outside the data folder, its own temporary folder and a
  place the user picked; system folders are refused even when picked.
- `Kept`: JSON files written atomically in the data folder; a file that cannot
  be read is set aside with a `.bad` extension.
- `config.toml`: a small TOML reader, all the setting types and their
  defaults, a report of unknown keys and wrong values, and single-key editing
  that keeps the comments (those after a value too) and the order
  (`ConfigEdit`).
- i18n: `tr` / `trf`, tab-separated language files, 11 translation files (from
  the source project, MIT) and a choice by the Mac's language.
- The app icon (drawn anew for Condu) and `scripts/make-icon.swift`, which
  makes it.

### Added: Phase 1, Island shell

- Placement measured from the screen: on a screen with a notch the island is
  the notch made wider, with content in the two "ears", and opens downwards;
  on a screen without one it is a pill at the top centre, as tall as the menu
  bar. There is no table of models.
- The island window: a borderless panel that does not activate, above the menu
  bar, on all Spaces; glass (blurred) or a plain background.
- Spring-based size animation; a timer that runs only while something moves.
- Visibility rules: hiding in a full-screen app, pausing, four idle looks
  (clock, thin line, empty pill, hidden), the pointer's dwell time.
- Several screens: the screen the pointer is on, the main screen, or a fixed
  screen.
- The `Painter` drawing toolkit, hit regions, a scrolling list, real text
  fields, the drag-and-drop groundwork (taking files and dragging them out).
- A tab row with 15 tabs; the open tab is remembered across restarts. For the
  tabs, the `Panel` base class, `PanelHost`, `Services` and the registration
  point; a placeholder for a tab whose content is not written.
- Themes: automatic (black on a notch, glass elsewhere), 11 built-in sets, the
  user's own sets, opacity, the Mac's accent colour.
- The pop-up queue and its drawing (level, single word, two-line message).
- The skeleton of the Settings window: 11 pages, every change straight into
  `config.toml`.
- Live watching of `config.toml`: the island follows as soon as the file is
  edited.
- The menu bar icon (Settings, Pause, Restart, Quit); a single-instance check;
  opening the app again brings up Settings.
- The start-at-login adapter (`SMAppService`, a user LaunchAgent on macOS
  11–12); off by default, not tested yet.
- Command line: `--data-dir`, `--settings`, `--version`, `--help`, `--e2e`.
- The end-to-end test groundwork: a control socket that opens only with
  `--e2e <socket>` and takes one JSON command per line, and 15 shell
  scenarios.
- Off-screen drawing tests and `make shots`.

### Known gaps

- **Phase 4 was not tried against the real thing** where that needs a
  permission only the user can give, or would change the user's Mac. Driven
  with scripted adapters and drawing tests only: asking Apple's Music by
  AppleScript, and whether its notices still carry the expected fields on this
  macOS (with Spotify the cover, the running time and the buttons were tried
  by hand and work; seeking was not tried); switching dark mode through System Events; the volume keys and Caps
  Lock through the event tap; the Bluetooth list, connecting and
  disconnecting; looking for Wi-Fi networks, their names with Location and
  the Wi-Fi switch; really ending an app.
- The real Notification Centre database was never read: its layout is
  macOS' own and undocumented, and on macOS 26 it was not seen. The reader
  follows the layout known from earlier versions and says "can't read"
  otherwise.
- What plays in a browser is not shown; the Task Manager has no GPU;
  Bluetooth, Night Shift, Focus and the brightness cannot be switched; a
  Bluetooth device's battery is not shown. macOS has no public way for any
  of them. Joining a Wi-Fi network is not offered.
- After Accessibility is given, Condu takes the volume keys within a few
  seconds only if the user got to that page by the button in Settings;
  otherwise at its next start or when the Mac wakes.
- Putting a picture on the real desktop and the user's own back
  (`CONDU_LIVE_DESKTOP=1`) was not run at the phase gate; it was run after
  the fix above, with an ordinary picture file on the desktop. The test Mac's
  own wallpaper is an aerial system one, and whether that comes back exactly
  through the public API has not been tried.
- macOS changes only the Space in front and does not tell an app what other
  Spaces show; a dynamic or animated system wallpaper may not come back
  exactly as it was.
- "Deny" in macOS' Keychain window after "Unlock…" was only tried with a
  stand-in ("Always Allow" was done by hand and lasts). Real Outlook and Todoist links were not tried.
- The picture services are other people's; their addresses, limits and
  answers can change.
- The new tabs of Phase 3 and Phase 4, like the earlier ones, were driven
  through the control socket, not by hand.
- One tab is a placeholder: Tools (screenshots, converting files); Phase 5.
- The scripts for the `make measure` and `make package` targets are not
  written yet; Phase 6.
- The new texts that are specific to Condu, the six of Phase 3 and the 32
  of Phase 4 among them, are translated into Turkish only; in the other ten
  languages they show in English.
- Reminder sentences and the dates in tasks are read in English only.
- Dragging out of the shelf and the clipboard list, dropping files from
  Finder and the ⌥Space key itself have only been driven through the control
  socket, not tried by hand.
- Memory and processor use have not been measured. (One look at a normal
  start of the built app at the Phase 4 gate: 12 seconds without a crash, no
  network connection, about 50 MB of memory. An observation, not a
  measurement.)
- The app has only been run on a MacBook Air M2 (Mac14,2), macOS 26.3.1.
