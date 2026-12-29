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
- [ ] `docs/STATUS.md` describes what works as of that phase, with today's number of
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

## Next

What is meant to come, in this order; it may change with what users say. New ideas
are added here, and what a version has no room for moves to the next. A version
is started only when the user says so and passes the gate above. How one is made is
in [CONTRIBUTING.md](../CONTRIBUTING.md#releases), what is out already in the
[CHANGELOG](../CHANGELOG.md).

### First

- [ ] 0.2.0, and with it the first real update of an installed Condu.
- [ ] The MacBook Pro with a Dynamic Island in place of the notch: nobody has tried
      Condu there. Its camera doesn't touch the edge, and macOS' own island may lie
      over Condu's. Find somebody who has one, or say in the README that it is untried.
- [ ] By hand: two screens on macOS 27, and a long sleep.
- [ ] A question in the guide: why the music isn't on the island (it plays in a
      browser, or the app in front has a long menu).

### 0.3.0: Condu explains itself

From somebody who tried it: what a tab or button does shows only by trying, and the
keys nowhere.

- [ ] **Settings that read at a glance,** before the two new pages below; `config.toml`
      stays as it is:
  - rows in titled boxes, as in System Settings: Look alone has 19 in one list;
  - sizes and corners in a "Fine tuning" part that is closed at first, with a button
    back to the defaults;
  - a row that has no effect just now is hidden, a misplaced one moves (the song's
    title to Music, the daily wallpaper), times are in seconds, an example in an
    empty field doesn't pass for a value;
  - a key is set by pressing it, not by writing "ctrl+shift+4".
- [ ] **Names under the pointer:** resting on a tab or on a button that is only a
      symbol shows its name, and its key if it has one.
- [ ] **A page "Keys and help" in Settings,** opened from the menu bar icon too: every
      key as it is set now, in readable form, and a button that opens the guide.
- [ ] **One message at the first start:** point here to open, this key to search. No
      tour in many steps.
- [ ] **What Condu did today:** one page in Settings with every request, every file
      written, every program started and every permission used, and what for. Kept in
      memory only, and without what was searched for or a calendar's link.
- [ ] **One ear:** where a long menu leaves room on one side of the notch only, the
      closed island widens there, so the music doesn't vanish with Chrome in front.
- [ ] The first press of a player's button after a start, or of the Dark mode tile,
      makes the island wait about 0.1 s while macOS loads AppleScript: send the events
      by hand in the background, as the questions to the players already are.
- [ ] Scrolling the Task Manager takes about 6% of the Mac: draw its four tiles once a
      look and not at every frame, and keep the fonts of the texts instead of making
      them anew ([footprint.md](footprint.md), in Turkish).

### 0.4.0: the tabs work together

- [ ] **A button to join a call,** in the calendar and in the popup that tells of the
      event ten minutes before.
- [ ] **From one tab to the next:** a copied text becomes a reminder or a note, a file
      on the shelf goes to the converter. A button beside the thing, never a suggestion
      that comes by itself.
- [ ] Dates and reminder sentences in the user's language, Turkish first: the copied
      text needs it.
- [ ] **Reminders that repeat:** every day, week or month, by the words ("water every
      day 9am") or a button beside the reminder. Said once after days with the Mac off,
      not once for each day; removing it ends them all.
- [ ] AirDrop from the shelf.
- [ ] At the first start, a choice of tabs in place of all fifteen at once.
- [ ] The three bars beside a song cost macOS' window server
      [about 7%](GUIDE.md#performance) of one core: less.

### 0.5.0

- [ ] **YouTube Music** in the Music tab, by the title of its tab in the browser, which
      names the song only while it plays (tried with Chrome). Switched off at first,
      and the browser is asked only while it plays sound. No artist, cover or buttons:
      the title doesn't have them.

## Later

Notes, not plans.

- **VoiceOver** reads the island and presses its buttons; the names of 0.3.0 are what
  it would say.
- **While you were away:** back at the Mac, one line on the closed island says how
  long, how many notifications, what comes next.
- The updates' file says which macOS a version needs, so an older Mac is told that
  and not only that installing failed. It has to be out before the next time the
  oldest macOS is raised.
- Another program writes one line on the island, by a `condu://` address: off at
  first, plain text only, nothing is ever run. Only if somebody asks for it.
- Really running on macOS 12–15 in a virtual machine and on a screen without a
  notch, and ticking off the lists in [TEST-PLANI.md](TEST-PLANI.md) (in
  Turkish).

## Out of scope

The following will not be done; the reasons are in [ANALIZ.md](ANALIZ.md),
section 6, and [adr/](adr/) (both in Turkish), or stand here:

- Changing or hiding the Dock ([ADR 0003](adr/0003-dock-yok.md)).
- Private frameworks, administrator rights, a privileged helper,
  `defaults write` ([ADR 0002](adr/0002-yalnizca-public-api.md)).
- Support for Intel Macs (arm64 only).
- Live Activities of macOS: they are written in SwiftUI, which Condu doesn't use.
- Plug-ins: other people's code inside Condu would make what it says about itself
  untrue.
- A panel for coding agents: there are apps for just that.
