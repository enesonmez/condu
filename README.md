<div align="center">

<img src="docs/pictures/logo.png" width="96" alt="Condu's logo">

# Condu

[![Tests](https://github.com/enesonmez/condu/actions/workflows/test.yml/badge.svg?branch=main)](https://github.com/enesonmez/condu/actions/workflows/test.yml)
[![Release](https://img.shields.io/github/v/release/enesonmez/condu?label=release&color=0E262B)](https://github.com/enesonmez/condu/releases/latest)
[![Licence](docs/pictures/licence.svg)](LICENSE)

**Your everyday tools, in your Mac's notch.**

Music, calendar, todos, notes, clipboard, search and more.<br>
Point at the top of the screen and they are there; move away and they are gone.

<a href="https://github.com/enesonmez/condu/releases/latest/download/Condu.dmg"><img src="docs/pictures/download.svg" width="300" alt="Download Condu for Mac"></a>

**Free** and open source · **3 MB** · **macOS 12+** · **Apple silicon**

<img src="docs/pictures/tour.gif" width="640" alt="The island opens out of a Mac's notch when the pointer comes near, shows Calendar, Notes, Clipboard, Wallpapers, Task Manager and Music, and closes over the song that plays">

<sub><b>Made by <a href="https://github.com/enesonmez">@enesonmez</a> and <a href="https://github.com/mustgndgd">@mustgndgd</a></b></sub>

</div>

## What is in it

| | |
|---|---|
| <img src="docs/pictures/music.png" width="400" alt="The Music tab"><br>**Music** from Apple Music and Spotify | <img src="docs/pictures/search.png" width="400" alt="The Search tab"><br>**Search** for apps, files and settings, with ⌥Space |
| <img src="docs/pictures/clipboard.png" width="400" alt="The Clipboard tab"><br>**Clipboard**: what you copied, ready to copy again | <img src="docs/pictures/widgets.png" width="400" alt="The Widgets tab"><br>**Widgets**: the weather, your drives and a timer |
| <img src="docs/pictures/wallpapers.png" width="400" alt="The Wallpapers tab"><br>**Wallpapers**, a new one every day if you like | <img src="docs/pictures/controls.png" width="400" alt="The Quick Controls tab"><br>**Quick Controls**: Wi-Fi, dark mode, volume and more |

Also Calendar, Todo, Notes, AI, File shelf, Task Manager, Screen time,
Notifications and Tools (screenshots and a file converter). Each tab can be
switched off. The line along the island's lower edge says how far a song, a timer or
the last hour before an event is. On a screen without a notch Condu is a small pill at
the top edge.
**[The guide](docs/GUIDE.md#the-tabs) shows every tab.**

## Why Condu

The small things we need all day on a Mac each lived in an app of their own:
clipboard history, notes, a calendar, a task manager, a place to park files. We
wanted them in one spot, and the ease of knowing they are there.

- **Small.** Native Swift and AppKit, no third-party libraries. A closed tab does
  no work.
- **Private.** No account and no tracking. What it keeps stays on your Mac.
- **Out of the way.** It hides for fullscreen apps and never comes to the front
  over the app you work in.
- **Careful with your Mac.** No administrator password and no private frameworks.
  Every macOS permission is optional, and none is asked for out of the blue.

## Install

1. [Download Condu.dmg](https://github.com/enesonmez/condu/releases/latest/download/Condu.dmg)
   and open it.
2. Drag Condu to Applications and start it from there. It is signed and checked by
   Apple; macOS asks once whether you want to open an app from the internet.
3. Point at the top of the screen. The settings are under the capsule icon in the
   menu bar.

To hear of new versions, switch on **Look for updates** in **Settings, General**.

## What goes online

Nothing, until you ask for something that lives there: a calendar you follow, the
weather for a place you typed, wallpapers, lyrics, a song's cover from Spotify, an
update. [Who is asked, and what they get](docs/GUIDE.md#what-goes-online).

## Status

It is early. Good to know before you install it:

- It was used by hand on macOS 26 and 27 only. It is built for macOS 12 and later,
  but nobody has started it on 12 to 15 yet.
- It does not run on Intel Macs.
- It can't see what plays in a browser: macOS has no public way to ask.
- VoiceOver can't read the island yet.
- Much of the wording in ten of its 12 languages comes from a language model.

[The whole list](docs/STATUS.md): what works, and what is not proven yet.

## Read more

| | |
|---|---|
| [Guide](docs/GUIDE.md) | every tab, setting and key, the permissions, common questions |
| [Privacy](docs/PRIVACY.md) | what is read, what is kept, what goes online |
| [Security](SECURITY.md) | what Condu can change on your Mac, and what stops it |
| [Roadmap](docs/ROADMAP.md) · [Changelog](CHANGELOG.md) | what comes next, what changed |

## Build it yourself

You need a Mac with Apple silicon and Apple's Command Line Tools
(`xcode-select --install`), not Xcode.

```sh
make app      # build/Condu.app: release build, signed
make signing  # once, if you like: macOS then keeps Condu's permissions from build to build
open build/Condu.app
```

## Contributing

Bug reports, translations and code are welcome, most of all from a Mac without a
notch or with an older macOS. [Open an issue](https://github.com/enesonmez/condu/issues)
or read [CONTRIBUTING.md](CONTRIBUTING.md) first.

## Licence

[MIT](LICENSE).

Condu's design was inspired by
[PixelPerch](https://github.com/Rover1218/PixelPerch) by Rover1218 (MIT); the
translations and the format of the settings file come from there. The app
itself is written for the Mac in Swift. The brand icons are from
[Lobe Icons](https://github.com/lobehub/lobe-icons) (MIT); the logos belong to their
owners and only point to their services. The licences of these parts are in
[THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).

Condu has nothing to do with Apple or any of the services it links to.
