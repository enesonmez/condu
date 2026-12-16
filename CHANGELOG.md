# Changelog

This file follows the [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
layout; version numbers follow [Semantic Versioning](https://semver.org/). No
version has been released yet.

## [Unreleased]

The version number in the code is 0.1.0. Phases 0, 1 and 2 are finished; Phase
3 (Network) is next. Eight of the fifteen tabs work; the seven tabs of the
later phases show "Coming in a later version".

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

- The "Wallpaper" colour set does not take colours from the desktop picture
  yet; it looks like glass.
- The system sources that trigger pop-ups (volume, Caps Lock…) do not exist;
  Phase 4.
- The scripts for the `make measure` and `make package` targets are not
  written yet; Phase 6.
- The new texts that are specific to Condu are translated into Turkish only;
  in the other ten languages they show in English.
- Reminder sentences and the dates in tasks are read in English only.
- The Calendar tab is ready to show calendars followed by link, and the
  Widgets tab has a place for a weather tile, but the parts that fetch them do
  not exist; Phase 3.
- Dragging out of the shelf and the clipboard list, dropping files from
  Finder and the ⌥Space key itself have only been driven through the control
  socket, not tried by hand.
- Memory and processor use have not been measured.
- The app has only been run on a MacBook Air M2 (Mac14,2), macOS 26.3.1.
