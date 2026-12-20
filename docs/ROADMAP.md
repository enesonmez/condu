# Roadmap

Condu is being written in seven phases. A phase does not count as finished,
and the next one does not start, until it has passed the gate below and the
user says to go on. This page says where the plan stands and what comes next.
What each finished phase brought, with the numbers measured at its gate, is in
the [CHANGELOG](../CHANGELOG.md).

## The phase gate

A phase closes when all of these hold:

- [ ] `make test` is green (unit and drawing tests).
- [ ] `make e2e` is green (the real app, with a temporary data folder). The
      tests that were skipped are written down one by one; one that cannot run
      because it needs a permission is "waiting for permission", not passed.
- [ ] `make gates` is clean.
- [ ] The pictures of `make shots` were looked at, at the usual and the narrow
      width, and `make pictures` was run, so the README shows the current ones.
- [ ] `README.md` describes what works as of that phase, with today's number of
      tests and size; what was not tried for real is under "Not proven yet".
- [ ] `CHANGELOG.md` has the phase with the numbers of its gate,
      [footprint.md](footprint.md) the size, this page the new status. Every
      other document that became untrue was corrected (who owns which fact:
      [CLAUDE.md](../CLAUDE.md#every-fact-has-one-home)).
- [ ] A local commit was made. It is pushed only after the user has approved
      that push.

## Status

| Phase | Name | What it is | Status |
|---|---|---|---|
| 0 | Foundation | the project, settings, the write gate, translations, themes, the gate scripts | finished, 16 December 2026 |
| 1 | Island shell | the island itself, its tabs row, popups, the menu bar icon, the Settings window, the end-to-end tests | finished, 16 December 2026 |
| 2 | Local tabs | Notes, Todo, Calendar with reminders, Search, AI, File shelf, Clipboard, Widgets | finished, 16 December 2026 |
| 3 | Network | calendars followed by link, weather, Wallpapers, the colours of the desktop's picture, fetching lyrics | finished, 17 December 2026 |
| 4 | System tabs | Music, Quick Controls, Task Manager, Screen time, Notifications, the popups from the Mac | finished, 17 December 2026 |
| 5 | Tools | screenshots and the file converter | finished, 18 December 2026 |
| 6 | Completion | see below | next, not started |

## Phase 6: Completion

- All the settings pages.
- The translation of the texts specific to Condu into the other ten languages,
  and a test that every key in the code is in the language files.
- Testing start at login on macOS 11 and 12, which need another way than 13 and
  later (off by default; tried on macOS 26.3.1 only).
- The update check (off by default; the flow stays off until an address is
  set), and with it its two rows in Settings: the switch "Look for updates"
  (`[general] updates`, which the file knows already) and the button "Look now".
- Packaging (`scripts/package.sh`: `.zip`, `.dmg`).
- Measuring memory and processor use (`scripts/measure.sh` →
  [footprint.md](footprint.md)), the 15-second look of Screen time and the
  open Task Manager among them.
- The write fence: the app is run end to end under `sandbox-exec`, so that it
  cannot write outside the data folder (and the folders the tests themselves
  make, where the converter puts its results). If the tool is missing, the test
  counts as "skipped", not "passed".
- A 60-second endurance scenario.
- Trying by hand what the tests cannot: the list is in
  [TEST-PLANI.md](TEST-PLANI.md), section 10 (in Turkish).
- A last pass over the documents.

## Out of scope

The following will not be done; the reasons are in [ANALIZ.md](ANALIZ.md),
section 6, and [adr/](adr/) (both in Turkish):

- Changing or hiding the Dock ([ADR 0003](adr/0003-dock-yok.md)).
- Private frameworks, administrator rights, a privileged helper,
  `defaults write` ([ADR 0002](adr/0002-yalnizca-public-api.md)).
- Support for Intel Macs (arm64 only).

## Ideas for after 1.0

None of these is planned; they are only notes.

- Reading reminder sentences in languages other than English.
- Really running on macOS 11–15 in a virtual machine, on a Mac without a notch
  and on an external screen, and ticking off the lists in
  [TEST-PLANI.md](TEST-PLANI.md) (in Turkish).
- A Developer ID signature and notarisation.
