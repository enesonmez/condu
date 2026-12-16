<div align="center">

<img src="docs/pictures/logo.png" width="88" alt="Condu's logo">

# Condu

**A Dynamic Island for the Mac's notch. One small native app, written in Swift.**

![macOS 11+](https://img.shields.io/badge/macOS-11%2B-000000)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-555555)
![Size: about 2.1 MB](https://img.shields.io/badge/size-2.1%20MB-brightgreen)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue)](LICENSE)

> **Condu is an unofficial macOS adaptation** of a Dynamic Island app for
> Windows 11; [Licence](#licence) says which one and what comes from it. The
> name is Turkish "kondu" (it perched) plus "conduct".
>
> **It is early.** The island and eight of its fifteen tabs work; the rest is
> being built one phase at a time. [Status](#status) says exactly what works
> today.

</div>

Condu sits at the top of your screen. On a MacBook with a notch it *is* the
notch, made a little wider, with the day on one side and the time on the
other. On any other screen it is a small pill hanging from the top edge. Point
at it and it opens downwards into a row of tabs.

<div align="center">
<img src="docs/pictures/calendar.png" width="520" alt="The open island with the Calendar tab: the picked day and its reminders at the left, the month at the right">
</div>

- **Light.** The whole app is about 2.1 MB today and may never be larger than
  10 MB: every build is checked against that limit. No frameworks are bundled
  and there are no third-party dependencies.
- **Private.** No account and no tracking. What it keeps stays in one folder in
  your Library. Today the app itself contacts nothing on the internet at all.
- **Out of the way.** It hides for fullscreen apps, never comes to the front
  over the app you work in, and can hide completely until you point at it.
- **Keeps its hands off the system.** No administrator password, no helper
  tools, no private frameworks, no changes to other apps' settings. Every file
  it writes goes through one gate that refuses anything outside its own
  folders. See [SECURITY.md](SECURITY.md).

## Contents

[Status](#status) · [Install](#install) · [The island](#the-island) ·
[The tabs](#the-tabs) · [Coming next](#coming-next) · [Keys](#keys) ·
[Permissions](#permissions) ·
[What goes online](#what-goes-online) · [Your data](#your-data) ·
[Questions](#questions) · [Build it yourself](#build-it-yourself) ·
[Contributing](#contributing) · [Licence](#licence)

## Status

Version 0.1.0, not released. Phases 0 to 2 of 7 are done; phase 3 (things from
the internet) is next. The full plan is in [docs/ROADMAP.md](docs/ROADMAP.md).

Phase 2 closed with 194 unit and drawing tests and 30 end-to-end tests passing,
none skipped, on the one Mac named below. The app is 2,049 KB (2,128 KB on
disk) of the 10,240 KB it may be.

**Works today**

- **The island** itself: placed by measuring the screen, opening and closing,
  colours, shapes, several screens, popups, settings, a live `config.toml`, a
  menu bar icon, 12 languages. See [The island](#the-island).
- **Eight tabs:** Notes, Todo, Calendar with reminders, Search, AI, File shelf,
  Clipboard and Widgets (drives and a timer). See [The tabs](#the-tabs).
- **One key that works in every app:** ⌥Space opens Search.

**Not there yet**

- Seven tabs still say "Coming in a later version": Music, Wallpapers, Tools,
  Task Manager, Screen time, Notifications and Quick Controls. See
  [Coming next](#coming-next).
- The Settings window already lists the switches of later phases; those are
  saved but do nothing yet.
- Texts that are new in Condu are translated into Turkish only so far; in the
  other ten languages they still show in English.
- The reminder line and the dates in a task are read in English only ("call mum
  6pm", "friday"), whatever language Condu speaks.

**Not proven yet**

- Condu has only been *run* on one machine: a MacBook Air M2 (Mac14,2) with
  macOS 26.3.1. It is built for macOS 11.0 and every newer API is guarded, and
  placement on other Macs is tested with their screen measurements, but nobody
  has started it on macOS 11 to 15, on a Mac without a notch or with an
  external display.
- The tabs have been driven through the app's test channel, which goes through
  the same code as the mouse and the keyboard, but not by hand yet. That
  matters most for three things the channel cannot do for real: dragging a file
  out of the shelf or out of the clipboard list into another app, dragging
  files from Finder onto the island, and pressing ⌥Space itself (the tests'
  copy of the app does not register the key, so it takes none from you).
- "Start when I log in" is wired to macOS but has not been tested.
- The "Wallpaper" colour set does not read the desktop picture yet; it looks
  like "Glass" for now.
- Memory and processor use have not been measured.

## Install

There is no download yet. Until the first release, build it yourself: it takes
one command and no Xcode. See [Build it yourself](#build-it-yourself).

Condu needs a Mac with Apple silicon and macOS 11 (Big Sur) or later. It does
not run on Intel Macs.

## The island

Point at the island to open it; move away and it closes. Click the capsule icon
in the menu bar for **Settings…**, **Pause the island**, **Restart Condu** and
**Quit Condu**.

- **Placed by measuring the screen.** With a notch: the closed island is the
  notch made wider, what it shows sits in the two "ears" beside the notch, and
  it opens downwards. Without one: a pill in the middle of the top edge, as
  tall as the menu bar. No table of Mac models is involved, so a new model
  needs no update.
- **Opening and closing.** Rest the pointer on it (250 ms by default) or click
  it; it closes shortly after the pointer leaves, or at once when you click
  somewhere else. It stays open while you type in one of its fields.
- **Tabs.** **Settings, Tabs** switches each one on or off. To reorder them,
  change the `panels` list in `config.toml`. Scrolling over the tab row moves
  from one tab to the next. The tab you had open is remembered over a restart.
- **When nothing is going on**, the closed island can show a clock, a thin
  line, an empty pill, or nothing at all until you point at it (**Hidden**). On
  a notch the thin line is the notch itself.
- **Shape.** Hanging from the edge or floating below the menu bar.
- **Several screens.** On the screen the pointer is on, the main one, or a
  fixed one.
- **Fullscreen.** The island hides while an app has the screen to itself. That
  can be switched off in **Settings, Appearance**.
- **Popups.** The island shows a word or a two-line message for a moment, one
  at a time, and keeps the ones that must be seen until it is free. Today a
  reminder, a timer that ended and "Copied" use them; volume and the like come
  with phase 4.

  <img src="docs/pictures/popup.png" width="404" alt="A reminder shown by the closed island">

- **Settings.** A normal Mac window, opened from the menu bar icon. Every
  change is written straight into `config.toml`, one key at a time, so your
  comments and order in that file stay.
- **Live `config.toml`.** Edit the file in any editor and the island follows at
  once. A typo never stops it: the problem is listed in Settings, Data & about,
  and the default is used.
- **A menu bar icon.** It can be switched off; opening Condu again then brings
  up Settings.
- **12 languages**, following the Mac or picked in Settings: English, Deutsch,
  Español, Français, हिन्दी, 日本語, 한국어, Português (Brasil), Русский, Türkçe,
  Tiếng Việt and 简体中文. The translations come from the source project.

**Colours**: **Settings, Appearance** has the sets (Automatic, Wallpaper, Glass,
Mono, Black, Graphite, Light, Ocean, Forest, Sunset, Rose, Violet), **Opacity**
(20 to 100 %) and **Use the Mac's accent colour**. Automatic is black on a
notch and glass elsewhere.

| Light | Ocean |
|---|---|
| <img src="docs/pictures/theme-light.png" width="420" alt="The island in the Light colours"> | <img src="docs/pictures/theme-ocean.png" width="420" alt="The island in the Ocean colours"> |

A set of your own is a few lines in `config.toml`:

```toml
theme = "dusk"

[themes.dusk]
backdrop = "glass"        # glass or solid
tint = "#1B1630B8"        # #RRGGBB or #RRGGBBAA
text = "#FFFFFF"
subtext = "#FFFFFF99"
accent = "#BEA6FF"
```

## The tabs

These eight work today. The pictures are drawn by the app's own drawing tests
with made-up content (`make pictures`).

| | |
|---|---|
| <img src="docs/pictures/notes.png" width="420" alt="The Notes tab"> | **Notes.** The notes at the left, the open one at the right. Whatever you write is saved by itself; a note is called by its first line. At most 100 notes. |
| <img src="docs/pictures/todo.png" width="420" alt="The Todo tab"> | **Todo.** Write a task and press Return. A day or time in the words ("pay rent friday") becomes its date; overdue ones turn red, done ones fold away under "3 done". |
| <img src="docs/pictures/calendar.png" width="420" alt="The Calendar tab"> | **Calendar.** The month and the picked day. Write "call mum 6pm", "dentist tomorrow 9:30" or "tea in 5 min" and the island says so when the time comes, open or closed. One that was due while Condu was off is said at the next start. Days with a reminder have a dot; the arrow keys walk through the days. |
| <img src="docs/pictures/search.png" width="420" alt="The Search tab with results for “no”"> | **Search** (⌥Space). Apps, pages of System Settings and files by name. Return opens, ⌘Return shows a file in Finder, the arrows move. With nothing typed: the last 10 things you opened from here. Files come from the Mac's own index (Spotlight's), by name only, from your home folder without its Library; `files = false` under `[search]` switches that off. "Search the web for …" is always the last row and opens your browser. |
| <img src="docs/pictures/search-sum.png" width="420" alt="The Search tab answering a sum"> | **Sums in Search.** Type `12*7+3` or `200*15%` and the answer is the first row; Return copies it. |
| <img src="docs/pictures/ai.png" width="420" alt="The AI tab"> | **AI.** Fourteen assistants (ChatGPT, Claude, Gemini, Perplexity, Copilot and others) one click away: a tile opens the site in your browser and nothing else. Choose which ones to show with `show` under `[ai]`, and add your own apps or sites with `[[ai.apps]]`; there is room for 21 tiles. |
| <img src="docs/pictures/shelf.png" width="420" alt="The File shelf tab"> | **File shelf.** Drag files onto the island and they wait here until you drag them out again, into a folder or another app, as a copy or a move. A click shows the file in Finder. Only where the files are is kept; the files stay where they were. At most 60. |
| <img src="docs/pictures/clipboard.png" width="420" alt="The Clipboard tab"> | **Clipboard.** The text, links, pictures and files you copied while Condu ran: click one to copy it again, pin it, search, or drag it out. What a password manager marks as private is not kept at all. On by default; **Settings, Clipboard** switches it off. More under [Your data](#your-data). |
| <img src="docs/pictures/widgets.png" width="420" alt="The Widgets tab"> | **Widgets.** Your drives and how full they are (a click opens one in Finder, the eject button ejects it), and a timer from 1 minute to 24 hours with 5, 15, 25 and 45 a click away. |
| <img src="docs/pictures/timer-closed.png" width="283" alt="The closed island showing a running timer"> | **The timer goes on while the island is closed**, which then shows the time left. It survives a restart, and when it ends the Mac plays a short sound and the island says so. |

## Coming next

None of this works yet. It is listed so you can see where Condu is going; each
phase ends only when its tests pass, and this README is updated then.

### Phase 3: things from the internet (next)

| Feature | What it will do |
|---|---|
| **Your calendars** | Google Calendar, Outlook or Todoist in the Calendar tab, by their secret link. Read only. |
| **Wallpapers** | Sections of pictures from Bing, Wallhaven and Picsum; "Daily" brings a new one every day. |
| **Weather** | In the Widgets tab, from Open-Meteo, once you typed a place. |
| **Synced lyrics** | In the Music tab, from LRCLIB. Off at first. |

### Phase 4: tabs that talk to macOS

| Tab | What it will do |
|---|---|
| **Music** | What Music or Spotify plays, with a seek bar. Not what plays in a browser: macOS has no public way to ask. |
| **Quick Controls** | Volume, output device, microphone, Wi-Fi and its networks, Bluetooth devices, dark mode, battery. |
| **Popups** | Volume, mute, Caps Lock, Bluetooth, Wi-Fi and notifications in the island for a moment. |
| **Task Manager** | What your Mac is doing, and a button to quit an app: after you confirm, politely first, and only your own apps. |
| **Screen time** | How long each app was in front, for at most 14 days. Names and minutes only. |
| **Notifications** | What Notification Centre holds, read only. |

Where macOS has no public way to switch something (Bluetooth on and off, Night
Shift, Focus, the brightness level), the tile will open that page of System
Settings instead of using a private one.

### Phase 5: tools

| Feature | What it will do |
|---|---|
| **Screenshots** | With macOS' own selection, kept in the tab. |
| **Convert files** | Pictures, sound, video, PDF and documents into other formats, next to the original, which is never changed or overwritten. |

### Phase 6: finishing

Every settings page, complete translations, a signed updater (off until the
project has a release address), `.zip` and `.dmg` downloads, measured memory
and processor use.

### Not coming

- **The dock.** The Windows original can replace the taskbar. Condu does not
  replace or hide the macOS Dock: that is not an app's business on a Mac.
  With it go Jump Lists, tray icons and Win+1 to 9.
- **Space to preview a file.** macOS has Quick Look.
- **A setup program.** A Mac app is one folder; drag it to Applications.

## Keys

| Key | What it does |
|---|---|
| ⌥Space, in any app | Opens Search with the keyboard in its field; again closes it |
| ↑ ↓ or Tab, in Search | Move through the results |
| Return, in Search | Opens the result; on a sum, copies the answer |
| ⌘Return, in Search | Shows the file in Finder |
| Return, in Todo and Calendar | Adds the task or the reminder |
| ← → ↑ ↓, in Calendar | Walk through the days, while the line is empty |
| Esc | Closes the island |

⌥Space is registered with macOS' own hot key service, which needs no
permission: Condu is told when the combination is pressed and sees no other
key. Change it with `hotkey` under `[search]` in `config.toml`
(`"ctrl+shift+k"`, for instance; a key always needs something held with it), or
set it to `""` for none. If macOS refuses the combination (another app holds
it, or it is no combination at all), the island says so once; pick another one.

Still to come:

| Key | What it will do | Phase |
|---|---|---|
| ⌃⇧4 | Screenshot | 5 |
| Volume and mute keys | Show the level in the island instead of macOS' own popup | 4 |

## Permissions

Condu asks for nothing today: no prompt from macOS appears for anything the
eight tabs do. Search asks the Mac's own index for file names in your home
folder, the clipboard history reads what you copy, and the shelf and the
clipboard list hand files to the app you drag them into; none of that needs a
permission.

One thing is stored outside Condu's folder, and only if you ask for it: with
**Keep copies from password managers too** on (`keep_private`, off at first),
those copies are sealed with a key that Condu puts into your login Keychain as
"Condu clipboard key". Until you switch that on and such a copy is made, there
is no Keychain item.

Later, each permission belongs to one optional feature. Without it that feature
is greyed out and says why; everything else works.

| macOS permission | What for | Phase |
|---|---|---|
| Accessibility | answering the volume keys itself, so the level shows in the island | 4 |
| Automation (Music, Spotify, System Events) | asking what plays; switching dark mode when you press its tile | 4 |
| Full Disk Access | reading Notification Centre, read only | 4 |
| Location | the names of Wi-Fi networks (macOS counts those as your location) | 4 |
| Bluetooth | listing your devices and saying when one connects | 4 |
| Screen Recording | screenshots | 5 |

Condu never asks for an administrator password, for any feature.

## What goes online

Today: **nothing from Condu itself.** The app contains no network code. Two
things open your browser, which then goes online as it always does, and only
when you click them:

| What you click | What opens in your browser | What that site gets |
|---|---|---|
| "Search the web for …" in Search | `https://www.google.com/search?q=…` | the words you typed |
| A tile in the AI tab | that assistant's site | a visit; nothing from Condu |

This is the whole list of what later phases will add. There is no account and
no tracking, and nothing about you or your files is sent.

| Service | When | What it gets |
|---|---|---|
| Open-Meteo | in the Widgets tab, once you typed a place | that place |
| Wallhaven, Picsum, Bing | in the Wallpapers tab, and once a day with "Daily" on | the section you look at |
| LRCLIB | while music plays, with "Synced lyrics" on (off at first) | the song's title and artist |
| Your calendar's service | once you pasted its link in Settings, Calendar | a request for that calendar, by its link |
| The update address | only once the project has one and "Look for updates" is on (off at first) | a request for the newest version |

The whole [privacy page](PRIVACY.md) is short, too.

## Your data

Everything is in one folder: `~/Library/Application Support/Condu/`.
**Settings, Data & about** shows it in Finder.

| What | Where |
|---|---|
| Settings | `config.toml` |
| Which tab was open last | `state.json` |
| Notes (at most 100) | `notes.json` |
| Tasks (at most 300) | `todos.json` |
| Reminders, until a week after their time (at most 200) | `reminders.json` |
| The last 10 things opened from Search | `search.json` |
| Where the files on the shelf are (at most 60; never the files themselves) | `shelf.json` |
| What you copied: text, links and the paths of files (200 at first) | `clipboard.json` |
| Pictures you copied (200 MB at first) | `clipboard/` |
| The timer | `timer.json` |

That is all there is today. Each tab's file is added to this table when the
tab is built. A file Condu can't read is put aside with `.bad` at the end of
its name instead of being overwritten.

**About the clipboard history.** These files are ordinary files in your
Library: anything that can read your home folder can read what you copied, as
with any clipboard manager. So:

- It only takes what you copy while Condu runs and the history is on, by
  looking at the clipboard's change counter every 0.7 seconds. What was on the
  clipboard before Condu started is not taken.
- What a password manager marks as private (the `org.nspasteboard` markers) is
  not kept at all. If you switch on **Keep copies from password managers too**,
  such text is sealed (AES-GCM, key in your login Keychain) before it is
  written, shown as dots and never searched.
- **Settings, Clipboard** switches the history off (`enabled = false` under
  `[clipboard]`), and `max_items` and `max_images_mb` set how much is kept. The
  trash button in the tab clears everything that is not pinned.

Every line of `config.toml` is optional; what is not there is the default.

```toml
theme = "auto"            # auto, wallpaper, glass, mono, black, graphite, light, ocean, forest, sunset, rose, violet
panels = ["search", "notes", "todo", "calendar", "clipboard"]   # the tabs to show, in this order

[general]
language = "system"       # or en, de, es, fr, hi, ja, ko, pt-BR, ru, tr, vi, zh-CN
follow = "follow"         # follow (the pointer), primary or fixed

[island]
idle = "clock"            # clock, line, pill or hidden
shape = "auto"            # auto, hanging or floating
expanded_w = 560
hover_delay_ms = 250

[search]
hotkey = "alt+space"      # "" for none
files = true              # false: apps, settings and sums only

[clipboard]
enabled = true
max_items = 200           # 10 to 2000
max_images_mb = 200       # 0 keeps no pictures
keep_private = false      # true: keep password managers' copies, sealed

[ai]
show = ["chatgpt", "claude", "gemini"]   # leave out to show all fourteen

[[ai.apps]]
name = "My assistant"
target = "https://example.com/"          # or the path of an app: "/Applications/Some.app"
```

To remove Condu completely: switch off "Start when I log in" if you had it on,
quit Condu, delete `Condu.app` and delete that folder. If you ever kept private
copies, also delete "Condu clipboard key" in Keychain Access.

## Questions

**Is this an official port?** No. It is an adaptation by other people, built
from scratch in Swift to do the same things the Mac way. The original's author
is not involved. Please report Condu's problems here, not there.

**Where is the dock?** Left out on purpose; see [Not coming](#not-coming).

**Does it work on my Mac?** It should on any Mac with Apple silicon and
macOS 11 or later, with or without a notch. It has only been run on a MacBook
Air M2 with macOS 26.3.1 so far. If it misbehaves on yours, that is exactly
what we want to hear.

**Does it work on an Intel Mac?** No. It is built for Apple silicon only.

**macOS says the app is from an unidentified developer.** Condu is signed
without a paid developer account and is not notarised. An app you built
yourself opens without that question.

**Something is wrong.** Open an issue in this repository and say what you did,
what happened, your Mac model and your macOS version. Don't put anything
private in it.

## Build it yourself

You need a Mac with Apple silicon and Apple's Command Line Tools
(`xcode-select --install`). Xcode is not needed.

```sh
make app      # build/Condu.app: release build, signed ad hoc
make test     # unit tests and drawing tests
make shots    # draws the island's pictures into build/shots
make pictures # shots, then copies the ones this README shows into docs/pictures
make e2e      # builds the app, starts it and drives it end to end
make gates    # size (10 MB at most), macOS 11 compatibility, forbidden-API scan
open build/Condu.app
```

`make all` runs app, tests, end-to-end tests and gates in one go. The
end-to-end tests start a copy of the app with a data folder of its own, so they
never touch your settings; the island will flicker at the top of your screen
while they run.

How the code is put together is in [CLAUDE.md](CLAUDE.md), for people as well
as for coding agents. The design notes in [docs/](docs) are in Turkish; the
roadmap there is in English.

## Contributing

Thank you for wanting to help. Keep each change to one fix or one feature, add
tests for it, and read [CONTRIBUTING.md](CONTRIBUTING.md) first. Three rules
are not up for discussion: the app stays under 10 MB, it uses public macOS APIs
only, and it never writes outside its own folders.

## Licence

[MIT](LICENSE).

Condu is an adaptation of [PixelPerch](https://github.com/Rover1218/PixelPerch)
by Rover1218 (MIT): its idea, its tabs, the format of `config.toml` and of the
language files, and the translations come from there. Condu's code is new and
its icon was drawn for it; the original's logo is not used. Condu is not made
or endorsed by its author.

The logos in `Resources/brands` belong to their owners and are only used to
point to their services. Most are from
[Lobe Icons](https://github.com/lobehub/lobe-icons) by LobeHub (MIT); see
`Resources/brands/LICENSE.txt`.

Condu has nothing to do with Apple, Microsoft or any of the services it links
to.
