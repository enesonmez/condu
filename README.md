<div align="center">

<img src="docs/pictures/logo.png" width="88" alt="Condu's logo">

# Condu

**A Dynamic Island for the Mac's notch. One small native app, written in Swift.**

![macOS 11+](https://img.shields.io/badge/macOS-11%2B-000000)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-555555)
![Size: about 1.8 MB](https://img.shields.io/badge/size-1.8%20MB-brightgreen)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue)](LICENSE)

> **Condu is an unofficial macOS adaptation** of a Dynamic Island app for
> Windows 11; [Licence](#licence) says which one and what comes from it. The
> name is Turkish "kondu" (it perched) plus "conduct".
>
> **It is early.** The island itself works; its tabs are being built one phase
> at a time. [Status](#status) says exactly what works today.

</div>

Condu sits at the top of your screen. On a MacBook with a notch it *is* the
notch, made a little wider, with the day on one side and the time on the
other. On any other screen it is a small pill hanging from the top edge. Point
at it and it opens downwards into a row of tabs.

- **Light.** The whole app is about 1.8 MB today and may never be larger than
  10 MB: every build is checked against that limit. No frameworks are bundled
  and there are no third-party dependencies.
- **Private.** No account and no tracking. What it keeps stays in one folder in
  your Library. Today it contacts nothing on the internet at all.
- **Out of the way.** It hides for fullscreen apps, never comes to the front
  over the app you work in, and can hide completely until you point at it.
- **Keeps its hands off the system.** No administrator password, no helper
  tools, no private frameworks, no changes to other apps' settings. Every file
  it writes goes through one gate that refuses anything outside its own
  folders. See [SECURITY.md](SECURITY.md).

## Contents

[Status](#status) · [Install](#install) · [The island](#the-island) ·
[Coming next](#coming-next) · [Keys](#keys) · [Permissions](#permissions) ·
[What goes online](#what-goes-online) · [Your data](#your-data) ·
[Questions](#questions) · [Build it yourself](#build-it-yourself) ·
[Contributing](#contributing) · [Licence](#licence)

## Status

Version 0.1.0, not released. Phases 0 and 1 of 7 are done; phase 2 is being
built. The full plan is in [docs/ROADMAP.md](docs/ROADMAP.md).

**Works today (phases 0 and 1, gate passed)**

- **The island, placed by measuring the screen.** With a notch: the closed
  island is the notch made wider, what it shows sits in the two "ears" beside
  the notch, and it opens downwards. Without one: a pill in the middle of the
  top edge, as tall as the menu bar. No table of Mac models is involved, so a
  new model needs no update.
- **Opening and closing.** Rest the pointer on it (250 ms by default) or click
  it; it closes shortly after the pointer leaves, or at once when you click
  somewhere else.
- **The tab row.** All 15 tabs are there and can be switched on, off and
  reordered. A tab that is not built yet says "Coming in a later version".
  The tab you had open is remembered over a restart.
- **Colours.** Automatic (black on a notch, glass elsewhere), ten more built-in
  sets, your own sets in `config.toml`, opacity from 20 to 100 %, and the Mac's
  accent colour.
- **Shape and rest.** Hanging from the edge or floating below the menu bar.
  When nothing is going on: a clock, a thin line, an empty pill, or nothing
  until you point at it.
- **Several screens.** On the screen the pointer is on, the main one, or a
  fixed one.
- **Popups.** The island can show a level, a word or a two-line message for a
  moment, one at a time, and keeps the ones that must be seen until it is free.
  Nothing on the Mac triggers them yet; that comes with phase 4.
- **Settings.** A normal Mac window, opened from the menu bar icon. Every
  change is written straight into `config.toml`, one key at a time, so your
  comments and order in that file stay. The window already lists the switches
  of later phases; those are saved but do nothing yet.
- **Live `config.toml`.** Edit the file in any editor and the island follows at
  once. A typo never stops it: the problem is listed in Settings, Data & about,
  and the default is used.
- **A menu bar icon** with Settings, Pause, Restart and Quit. It can be
  switched off; opening Condu again then brings up Settings.
- **12 languages**, following the Mac or picked in Settings: English, Deutsch,
  Español, Français, हिन्दी, 日本語, 한국어, Português (Brasil), Русский, Türkçe,
  Tiếng Việt and 简体中文. The translations come from the source project; texts
  that are new in Condu still show in English.

**In the code, phase 2 still open**

These three tabs are written and have their unit, drawing and end-to-end
tests, but phase 2 has not passed its gate as a whole yet:

- **Notes.** A list at the left, the open note at the right. Whatever you
  write is saved by itself.
- **Todo.** Write a task and press Return. A day or time in the words ("pay
  rent friday") becomes its date; overdue ones turn red, done ones fold away
  under "3 done".
- **Calendar.** The month, the picked day, and reminders: write "call mum 6pm",
  "dentist tomorrow 9:30" or "tea in 5 min" (in English) and the island says so
  when the time comes, open or closed. One that was due while Condu was off is
  said at the next start. Days with a reminder have a dot.

The other five tabs of phase 2 (AI, Search, File shelf, Clipboard, Widgets) are
being written and are not in a commit yet; do not count on them. The seven tabs
of later phases show the placeholder.

**Not proven yet**

- Condu has only been *run* on one machine: a MacBook Air M2 (Mac14,2) with
  macOS 26.3.1. It is built for macOS 11.0 and every newer API is guarded, and
  placement on other Macs is tested with their screen measurements, but nobody
  has started it on macOS 11 to 15, on a Mac without a notch or with an
  external display.
- "Start when I log in" is wired to macOS but has not been tested.
- The "Wallpaper" colour set does not read the desktop picture yet; it looks
  like "Glass" for now.

## Install

There is no download yet. Until the first release, build it yourself: it takes
one command and no Xcode. See [Build it yourself](#build-it-yourself).

Condu needs a Mac with Apple silicon and macOS 11 (Big Sur) or later. It does
not run on Intel Macs.

## The island

Point at the island to open it; move away and it closes. Click the capsule icon
in the menu bar for **Settings…**, **Pause the island**, **Restart Condu** and
**Quit Condu**.

**Tabs**: **Settings, Tabs** switches each one on or off. To reorder them,
change the `panels` list in `config.toml`. Scrolling over the tab row moves
from one tab to the next.

**Colours**: **Settings, Appearance** has the sets (Automatic, Wallpaper, Glass,
Mono, Black, Graphite, Light, Ocean, Forest, Sunset, Rose, Violet), **Opacity**
and **Use the Mac's accent colour**. A set of your own is a few lines in
`config.toml`:

```toml
theme = "dusk"

[themes.dusk]
backdrop = "glass"        # glass or solid
tint = "#1B1630B8"        # #RRGGBB or #RRGGBBAA
text = "#FFFFFF"
subtext = "#FFFFFF99"
accent = "#BEA6FF"
```

**When nothing is going on**, the closed island can show a clock, a thin line,
an empty pill, or nothing at all until you point at it (**Hidden**). On a notch
the thin line is the notch itself.

**Fullscreen**: the island hides while an app has the screen to itself. That
can be switched off in **Settings, Appearance**.

## Coming next

Unless a row says otherwise, none of this works yet. It is listed so you can
see where Condu is going; each phase ends only when its tests pass, and this
README is updated then.

### Phase 2: tabs that need nothing but your Mac (in progress)

| Tab | What it will do | Now |
|---|---|---|
| **Notes** | Write something down. It is saved by itself. | in the code |
| **Todo** | Tasks to tick off. "pay rent friday" gets that day. | in the code |
| **Calendar** | The month, and reminders: write "call mum 6pm" and the island tells you then. | in the code |
| **Widgets** | Your drives (a click opens them in Finder) and a timer. | being written |
| **AI** | ChatGPT, Claude, Gemini and others, one click away in your browser, plus apps of your own. | being written |
| **Search** (⌥Space) | Apps, System Settings pages, files and sums. With nothing typed, the last 10 things you opened. | being written |
| **File shelf** | Drop files on the island, go somewhere else, drag them out again. Only where the files are is kept. | being written |
| **Clipboard** | What you copied, to paste, pin, search or drag out. | being written |

### Phase 3: things from the internet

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
| **Popups** | Volume, mute, Caps Lock, Bluetooth, Wi-Fi, reminders and notifications in the island for a moment. |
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
and processor use, pictures in this README.

### Not coming

- **The dock.** The Windows original can replace the taskbar. Condu does not
  replace or hide the macOS Dock: that is not an app's business on a Mac.
  With it go Jump Lists, tray icons and Win+1 to 9.
- **Space to preview a file.** macOS has Quick Look.
- **A setup program.** A Mac app is one folder; drag it to Applications.

## Keys

Today the island is opened with the pointer: point or click to open, scroll
over the tab row to change tabs, click elsewhere to close. While you type in
one of its fields, Return adds the task or reminder and Esc closes the island.

Keys that work in every app come with their tabs:

| Key | What it will do | Phase |
|---|---|---|
| ⌥Space | Search | 2 |
| ⌃⇧4 | Screenshot | 5 |
| Volume and mute keys | Show the level in the island instead of macOS' own popup | 4 |

Search and screenshots will take other keys, or none, in Settings.

## Permissions

Condu asks for nothing today. Later, each permission belongs to one optional
feature. Without it that feature is greyed out and says why; everything else
works.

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

Today: **nothing.** The app contains no network code yet.

This is the whole list of what later phases will add. There is no account and
no tracking, and nothing about you or your files is sent.

| Service | When | What it gets |
|---|---|---|
| Open-Meteo | in the Widgets tab, once you typed a place | that place |
| Wallhaven, Picsum, Bing | in the Wallpapers tab, and once a day with "Daily" on | the section you look at |
| LRCLIB | while music plays, with "Synced lyrics" on (off at first) | the song's title and artist |
| Your calendar's service | once you pasted its link in Settings, Calendar | a request for that calendar, by its link |
| A web search, in your browser | only when you pick "Search the web for …" | the words you typed |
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

That is all there is today. Each tab's file is added to this table when the
tab is built. A file Condu can't read is put aside with `.bad` at the end of
its name instead of being overwritten.

Every line of `config.toml` is optional; what is not there is the default.

```toml
theme = "auto"            # auto, wallpaper, glass, mono, black, graphite, light, ocean, forest, sunset, rose, violet
panels = ["notes", "todo", "calendar"]   # the tabs to show, in this order

[general]
language = "system"       # or en, de, es, fr, hi, ja, ko, pt-BR, ru, tr, vi, zh-CN
follow = "follow"         # follow (the pointer), primary or fixed

[island]
idle = "clock"            # clock, line, pill or hidden
shape = "auto"            # auto, hanging or floating
expanded_w = 560
hover_delay_ms = 250
```

To remove Condu completely: switch off "Start when I log in" if you had it on,
quit Condu, delete `Condu.app` and delete that folder.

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
