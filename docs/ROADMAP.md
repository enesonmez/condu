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
| 6 | Completion | every settings page, the other ten languages, updates, packaging, the measurements, the write fence | written, at its gate on 23 December 2026; open until it was tried by hand (below) |

## Phase 6: Completion

Everything on Phase 6's list is written and tested, and the gate above was
passed on 23 December 2026; what it brought is in the
[CHANGELOG](../CHANGELOG.md). The phase stays open until its last item is
done, which no test can do:

- Trying by hand what the tests cannot: the list is in
  [TEST-PLANI.md](TEST-PLANI.md), section 9 (in Turkish). Its open boxes are
  the work that is left.

## Next: the first release

How a release is made is in
[CONTRIBUTING.md](../CONTRIBUTING.md#releases). Before the first one:

- [ ] The Apple Developer membership and its "Developer ID Application"
      certificate (only the user can).
- [ ] The key that updates are signed with (`make update-key`, only the user), and
      then its public half and the feed's address in the program. Until both
      are there the updater does nothing; see the README's
      [Updates](../README.md#updates).
- [x] Condu started on macOS 27: a second person ran all its tests there and
      used it by hand (2026-12-24).
- [ ] 0.1.0 as a pre-release, tried from a browser's download; then for everybody.
- [ ] 0.1.1, to see a real update.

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
- Really running on macOS 11–15 in a virtual machine and on a screen without a
  notch, and ticking off the lists in [TEST-PLANI.md](TEST-PLANI.md) (in
  Turkish).
