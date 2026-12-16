# Changelog

This file follows the [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
layout; version numbers follow [Semantic Versioning](https://semver.org/). No
version has been released yet.

## [Unreleased]

The version number in the code is 0.1.0. Phase 0 and Phase 1 are finished.
Phase 2 is in progress: three tabs are committed (`9c43d83`); AI, Search, File
shelf, Clipboard and Widgets are being written and are not listed here yet.
The seven tabs of the later phases show "Coming in a later version".

### Added: Phase 2, Local tabs (in progress, not through the phase gate yet)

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
- Shared helpers: `DateText` (day and month names by language), `Debounce`,
  `WallClock` (minutes of local time).
- Unit, drawing and end-to-end tests for these tabs.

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
- Translations of the new texts that are specific to Condu are missing; they
  show in English.
- Reminder sentences are read in English only.
- The Calendar tab is ready to show calendars followed by link, but the part
  that fetches them does not exist; Phase 3.
- The app has only been run on a MacBook Air M2 (Mac14,2), macOS 26.3.1.
