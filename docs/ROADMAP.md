# Roadmap

Condu is being written in seven phases. A phase does not count as finished,
and the next one does not start, until it has passed the gate below. This page
is updated at the end of every phase; the status is as of commit `9c43d83`.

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
| 2 | Local tabs | in progress (3 of 8 tabs committed) |
| 3 | Network | not started |
| 4 | System tabs | not started |
| 5 | Tools | not started |
| 6 | Completion | not started |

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
wallpaper (the code exists but is not wired up; Phase 3), translations of the
texts that are specific to Condu (Phase 6), testing start at login (Phase 6).

## Phase 2: Local tabs (in progress)

The tabs that need only this Mac and do not go online.

| Tab | Status |
|---|---|
| Notes | committed; has unit, drawing and E2E tests |
| Todo | committed; has unit, drawing and E2E tests |
| Calendar + reminders | committed; has unit, drawing and E2E tests |
| AI | being written (not committed) |
| Search (⌥Space) | being written (not committed) |
| File shelf | being written (not committed) |
| Clipboard | being written (not committed) |
| Widgets (drives, timer) | being written (not committed) |

The "being written" rows were written by looking at the files in the working
copy; it was not verified that these tabs' tests pass, and the documents do
not describe them as working.

Extra conditions for the gate: notes, tasks and reminders survive a restart;
the reminder pop-up is tested by moving the clock forward; the clipboard test
puts the previous clipboard back; the shelf only keeps where files are and
does not touch the files.

## Phase 3: Network

- Calendars followed by link (ICS, repeating events included); their place in
  the Calendar tab is ready.
- The Wallpapers tab and the theme that takes its colours from the wallpaper.
- Weather.
- Lyrics (they appear in Phase 4, together with the Music tab).

Rules: a `URLSession` with no cookies and no cache; every connection is
written into the table in [PRIVACY.md](../PRIVACY.md); the tests connect only
to a local fake server.

## Phase 4: System tabs

- Music (the playing track, controls).
- Quick Controls: volume, brightness steps, Wi-Fi, Bluetooth devices, dark
  mode. For settings with no public API (Bluetooth power, Night Shift, Focus,
  the brightness level) the matching System Settings page is opened.
- The volume and brightness pop-ups, catching the volume keys (with the
  Accessibility permission).
- Task manager: the user's own apps only, with an "End app" that asks first
  and tries to close politely first.
- Screen time.
- Notifications (read-only, with the Full Disk Access permission).

Rules: Wi-Fi, Bluetooth and dark mode are never really changed in tests; they
are tested with a fake adapter. The volume and wallpaper tests change the real
setting for a short time and put it back. Tests that need a permission are
reported as "waiting for permission" if it was not given.

## Phase 5: Tools

- Screenshots (with the Screen Recording permission).
- Converters (pictures, documents). The original file does not change and no
  file is ever overwritten; `FileGate` allows only the folder the user picked.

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
  cannot write outside the data folder. If the tool is missing, the test
  counts as "skipped", not "passed".
- A 60-second endurance scenario, the pictures for the documents, a last pass
  over the documents.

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
