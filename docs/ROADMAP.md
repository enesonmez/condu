# Roadmap

Condu is being written in seven phases. A phase does not count as finished,
and the next one does not start, until it has passed the gate below and the
user says to go on. This page says where the plan stands and what comes next.
What each finished phase brought, with the numbers measured at its gate, is in
the [CHANGELOG](../CHANGELOG.md). Since 0.2.0 the plan goes by versions.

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

| Phase or version | Name | What it is | Status |
|---|---|---|---|
| 0 | Foundation | the project, settings, the write gate, translations, themes, the gate scripts | finished, 16 December 2026 |
| 1 | Island shell | the island itself, its tabs row, popups, the menu bar icon, the Settings window, the end-to-end tests | finished, 16 December 2026 |
| 2 | Local tabs | Notes, Todo, Calendar with reminders, Search, AI, File shelf, Clipboard, Widgets | finished, 16 December 2026 |
| 3 | Network | calendars followed by link, weather, Wallpapers, the colours of the desktop's picture, fetching lyrics | finished, 17 December 2026 |
| 4 | System tabs | Music, Quick Controls, Task Manager, Screen time, Notifications, the popups from the Mac | finished, 17 December 2026 |
| 5 | Tools | screenshots and the file converter | finished, 18 December 2026 |
| 6 | Completion | every settings page, the other ten languages, updates, packaging, the measurements, the write fence | written, at its gate on 23 December 2026; open until it was tried by hand (below) |
| 0.2.0 | macOS 27 | the closed island makes room for the menu bar's icons there too, a thin line without the permission, less work while scrolling, macOS 12 as the oldest, the first real update of an installed Condu | out, 30 December 2026 |
| 0.3.0 | a look of its own | every tab, the closed island, the icon and the colours drawn anew, the island's edge, less work for the processor and the battery, "What's new" after an update | out, 31 December 2026 |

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

### 0.3.0: a look of its own

Condu's first look followed the source project closely. The new one was drawn before any
code, every tab in every state ([design/](../design), 30 December 2026). It is built tab by tab, and a tab is
finished only when its own states are drawn and tested as before.

- [x] **The island:** wider and lower (660 × 258 in place of 560 × 292), so that all tabs
      stand beside the notch, one click each, and never move; an orange dot says there is
      something new. Whoever has set a size of their own keeps it.
- [x] **Names under the pointer:** resting on a tab shows its name, and its key if it has
      one; so does, after half a second, a button that is only a symbol and doesn't explain
      itself. (Seven of some thirty: an ×, a + or an arrow needs none.)
- [x] **The edge:** the island's own lower edge shows how far something is, open and
      closed: a song (drag it to move in it), a timer, the last hour before an event, a
      conversion, a picture on its way. Nothing else uses it.
- [x] **One big fact** at the left of a tab and the work at its right, in round digits;
      no grey cards. What can be pressed is a capsule. The themes stay.
- [x] **Its own colour:** lime (#D3F24B) on petrol (#0E262B) as the accent of whoever has
      picked none, in place of the source project's cyan. The light theme gets a dark one
      of its own (#55730A): neither cyan nor lime can be read on white. The app's icon in
      the same look, with the edge and without the card.
- [x] The tabs: all fifteen, one after the other.
- [x] The closed island, what opens by itself, and a screen without a notch, in the same
      look.
- [x] **Speed,** every tab measured on what really runs: pictures and fonts are made ready
      once and not at every frame, and Quick Controls opens without waiting for macOS
      ([footprint.md](footprint.md), in Turkish). The three bars beside a song stay as they
      are: measured again, roughly, they took about 2% of a core.
- [x] **Battery and needless work,** the whole source read for it and every find shown by a failing
      test or a measurement first: nothing ticks or measures while the displays sleep, a wheel that moves
      nothing draws nothing, the Task Manager takes about two fifths less. `QuietTests` and
      `QuietE2E` fail when it comes back.
- [x] The first press of a player's button after a start, or of the Dark mode switch,
      no longer holds the island up while macOS loads AppleScript: they are plain Apple
      events now, sent in the background.
- [x] **What's new:** after an update the island says once that there is something new, and a
      click opens a page in Settings with a few lines that come with the app. Whoever never
      visits GitHub learned of nothing before.
- [x] The README's pictures, the tour and the guide show it. The tour is drawn by the tests too
      (`make pictures`), so it can't be left behind again.

### 0.4.0: Condu explains itself

From somebody who tried it: what a tab or button does shows only by trying, and the
keys nowhere.

- [x] **Settings drawn anew,** seven pages in place of fourteen, in the Mac's light and dark
      ([design/settings.py](../design/settings.py)); `config.toml` stays as it is:
  - [x] the window, with boxes in place of one list; the island's page with the island itself on
        it, its colours to click, and its sizes folded away with a button back to the defaults;
        each tab's settings under the island's row of signs; what has no effect is hidden, what
        was on the wrong page moved, times are in seconds;
  - [x] General, Popups, Permissions and About as drawn; a key is set by pressing it, not by
        writing "ctrl+shift+4".
- [x] **Back to the default settings,** one button in Settings, About Condu. It asks once
      more, and keeps the old `config.toml` beside the new one. Notes, lists, the
      clipboard's history and its settings, followed calendars and permissions stay.
- [x] **A page "Keys and help" in Settings,** opened from the menu bar icon too: every
      key as it is set now, in readable form, and a button that opens the guide.
- [x] **What an update brings, before it is installed:** at most three lines, on a page in the
      island ([design/talk.py](../design/talk.py)) and in Settings, General. They come signed in the updates' file, in every
      language. Seen for the first time with the update after 0.4.0.
- [x] **One message at the first start:** point here to open, this key to search. No
      tour in many steps. With it, the choice of tabs; all fifteen are on, so that nobody
      misses one.
- [x] **The window of `Condu.dmg` shows what to do:** Condu at the left, an arrow, the
      Applications folder at the right, large, on a ground in Condu's colours
      ([design/dmg.py](../design/dmg.py)).

### 0.5.0: the calendar understands you

- [ ] **A button to join a call,** in the calendar and in the popup that tells of the
      event ten minutes before.
- [ ] **Dates and reminder sentences in all twelve languages,** not in English only: "yarın 9:30
      dişçi" as well as "dentist tomorrow 9:30". English goes on working beside the user's own. A copied
      text that becomes a reminder (0.7.0) needs it too.
- [ ] **Reminders that repeat,** by the words ("water every day 9am"), in those languages too, or a button beside
      the reminder: every 20 minutes, every hour, every 2 hours, every day at 18:00,
      every Wednesday, every month. The number is free, not picked from a list. What was
      missed while the Mac was off or asleep is said once, not once for each time;
      removing it ends them all.
- [ ] **One ear:** where a long menu leaves room on one side of the notch only, the
      closed island widens there, so the music doesn't vanish with Chrome in front.

### 0.6.0: VoiceOver

A release of its own: every tab has to say what is in it.

- [ ] **VoiceOver** in all of Condu: it reads the island and presses its buttons, where the
      names of 0.3.0 are what it would say. The Settings window is ordinary and made for it
      already; it is tried by hand then, with the rest (`YA-5`).

### 0.7.0: the tabs work together

The new look keeps a place for these buttons; until then it stays empty.

- [ ] **From one tab to the next:** a copied text becomes a reminder or a note, a file
      on the shelf goes to the converter, a converted one to the shelf. A button beside
      the thing, never a suggestion that comes by itself.
- [ ] AirDrop from the shelf and of what was converted.

### 0.8.0

- [ ] **What Condu did today:** one page in Settings with every request, every file
      written, every program started and every permission used, and what for. Kept in
      memory only, and without what was searched for or a calendar's link.
- [ ] **YouTube Music** in the Music tab, by the title of its tab in the browser, which
      names the song only while it plays (tried with Chrome). Switched off at first,
      and the browser is asked only while it plays sound. No artist, cover or buttons:
      the title doesn't have them.

## Later

Notes, not plans.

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
