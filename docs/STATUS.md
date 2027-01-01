# Status

Version 0.4.0, out since 1 January 2027. What is finished and what comes next is in
[docs/ROADMAP.md](ROADMAP.md).

Today there are 939 unit and drawing tests and 96 end-to-end tests, on the one
Mac named below, and all of them pass.
Eight run only when asked for by hand, because they use the real internet or the
real Mac; which, and when each was last run, is in
[docs/TEST-PLANI.md](TEST-PLANI.md) (in Turkish). The app is 3,200 KB
(3,284 KB on disk) of the 10,240 KB it may be.

**How it is tested.** In the tests, everything
that talks to macOS is replaced by a stand-in that only does what the test
tells it, so that no test reads your notifications, asks your music player,
flips a switch of your Mac, takes a key from you or starts a program. That
keeps the tests honest about the tabs and harmless to run, and it also means
that only trying by hand shows how Condu gets on with the real thing. What has
**not been tried that way yet** is listed under "Not proven yet" below.

**Works today:** [the island](GUIDE.md#the-island) itself, all of its
[tabs](GUIDE.md#the-tabs), the popups from your Mac, colours from your desktop's picture
and the [keys](GUIDE.md#keys) that work in every app.

**Not there yet**

- What macOS has no public way for, or no reader for: making MP3, what plays in a
  browser, the graphics processor in the Task Manager, switching Bluetooth, Night
  Shift, Focus or the brightness, and spreadsheets without LibreOffice. The why of
  each is under [Questions](GUIDE.md#questions).
- Joining a Wi-Fi network from the list is not offered; the list only shows
  what is in range.
- **VoiceOver can't read the island yet:** it draws its tabs itself and doesn't tell
  macOS what is in them. The Settings window is an ordinary one.
- What Settings says about a mistake in `config.toml` is in English only.
- The reminder line and the dates in a task are read in English only ("call mum
  6pm", "friday"), whatever language Condu speaks.

**Not proven yet**

- **The translations.** What was written for Condu itself was put into the ten
  languages besides Turkish by a language model, and no native speaker has read it
  yet. If a line in yours is wrong or odd, please correct it:
  [how to](../CONTRIBUTING.md#translations).
- **The island's page about a newer Condu,** and the lines on it: made-up updates went all the way through in the
  tests, a real one comes with the update after 0.4.0.
- Condu has been *run* on macOS 26.3.1 and 27.3.1 (on a MacBook Air M2, Mac14,2,
  where it is made) and, by a second person, on macOS 27: all its tests, and by hand. A
  third person wrote of it from macOS 14 (25 December 2026). It
  is built for macOS 12.0 and every newer API is guarded, and
  placement on other Macs is tested with their screen measurements, but nobody
  has told of it on macOS 12, 13 or 15, on a Mac without a notch or on a MacBook
  Pro with a Dynamic Island in place of the notch. (One external
  display, which has none, was tried with the lid open and closed.)
- **The new look** (0.3.0): all fifteen tabs, the closed island and what opens by itself
  were tried by hand on one MacBook Air, with followed calendars, in Light and
  on a screen without a notch too. Not tried: the note before an event of a followed calendar.
- **New in 0.2.0,** tried by hand on 27.3.1 with one screen. Not tried: the volume
  keys and Caps Lock on an older macOS since they come through two event taps; the
  Accessibility permission given for some apps only; making room for the menu bar's
  icons with two screens and on 27.0 to 27.2; and, seen in tests only, the thin line
  without the permission.
- **The notifications of an app you switched off** in System Settings are
  listed all the same: macOS keeps them in its file, and nothing in it that
  Condu found tells them from the ones it shows. Close them once with ×.
- The real Notification Centre was read on macOS 26.3.1 and 27.3.1 only; its file has no
  documented layout, and on a macOS that keeps it differently the tab says it
  can't read it.
- **The converter.** Tried by hand with real files; what is left:
  - LibreOffice with a file that names something on the internet, such as a
    linked picture. (LibreOffice itself was tried, version 26.8.4);
  - a Mac that cannot write HEIC;
  - a removable drive, and macOS' question about the Desktop, Documents or
    Downloads folder when a result is put beside an original there. macOS
    26.3.1 did not ask, also without Full Disk Access; another version may.
- Also left to try by hand: ejecting a drive, a shelf file on a network share that
  is gone, a Mac without a battery, removing Condu completely, and the island
  going from one screen to another of the same size. The whole list is section 9 of [docs/TEST-PLANI.md](TEST-PLANI.md) (in
  Turkish): its open boxes and what it marks "Denenmeyen".
- Google and Outlook calendars were read with real accounts. A Todoist link was
  not; it is covered by made-up files.
- The picture services are other people's. Their addresses, limits and
  answers can change, and a section may then stay empty until Condu is
  updated.
- "Start when I log in" works on macOS 26.3.1. macOS 12 needs another way
  of doing it, which nobody has tried.
- **Updates and the downloaded app.** Three real updates were installed in
  Applications on macOS 27.3.1. From 0.1.0 to 0.2.0 macOS asked nothing, the settings, the notes
  and the Accessibility permission stayed, and the calendars opened. From 0.2.0 to 0.3.0 the
  island said that it is installed, and a click on that led to "What's new"; from 0.3.0 to 0.4.0 too, and
  the notes, tasks, clipboard and calendars were byte for byte the same. The other permissions
  were not looked at, nor an update on an older macOS. The released `.dmg` was downloaded and
  opened on the Mac it was made on, not on one that never had Condu.
- Memory and processor use were measured on one Mac only
  ([Performance](GUIDE.md#performance)). What Condu takes from the battery, and any of
  it on macOS 12 to 15, was not.
