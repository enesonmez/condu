# Changelog

This file follows the [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
layout; version numbers follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Tried by hand

- The update from 0.3.0 to the released 0.4.0, on 1 January 2027 in Applications on macOS 27.3.1: "Condu 0.4.0
  is installed" came once, a click opened About Condu, nothing was asked and nothing was lost.
- The window of the released `Condu.dmg`, the first that `make package` made.

## [0.4.0] - 2027-01-01

Condu explains itself: what you can set, which keys there are, and what an update brings.

![The Settings window on the page Island: the open island at the top, twelve sets of colours below it](https://raw.githubusercontent.com/enesonmez/condu/main/docs/pictures/settings.png)

- **Settings, drawn anew.** Seven pages in place of fourteen, light or dark as your Mac is. Each tab's settings stand behind its own sign, and what does nothing on your Mac is not offered.
- **The island in Settings.** It stands at the top of its page and changes before your eyes as you pick colours and sizes.
- **Every key on one page.** The keys that work in every app are changed by pressing the new ones.
- **Back to the default settings,** with one button. It asks first, keeps your old settings beside the new ones, and leaves your notes, tasks, clipboard and calendars alone.
- **What an update brings, before you install it:** in the island and in Settings, in your language. You will see it with the update after this one.
- **A greeting at the first start.** It shows where the island is and asks which tabs you want.
- **A window that says what to do** when you open `Condu.dmg`.

**If you update:** everything you have set stays as it is; it only stands in another place. The song's title and the thin line are with Music now, the daily wallpaper with Wallpapers.

**Update:** in Condu, Settings, General, press "Look now", then "Install and restart".

**Install:** open `Condu.dmg` and drag Condu to Applications. It needs a Mac with Apple silicon and macOS 12 or later, and is signed and checked by Apple. Every macOS permission is optional.

**Good to know**

- It was used by hand on one MacBook Air with macOS 27.3.1. Its unit and drawing tests also pass on macOS 15 and 26. From macOS 12 to 15 there is one user's report only, from macOS 14.
- VoiceOver can't read the island yet.

[What works and what is not proven yet](https://github.com/enesonmez/condu/blob/main/docs/STATUS.md) · [Report a problem](https://github.com/enesonmez/condu/issues)

## [Before 0.4.0]

What was done since 0.3.0, in full. It has a heading of its own so that the
release's page on GitHub shows only the above.

### Added

- **A greeting at the first start.** The island says where it is, opens when the pointer comes, and asks which
  tabs you want. All are on; what you switch off is remembered at once, and the page waits until you answer it. Who updates
  doesn't see it.
- **What an update brings, before you install it.** The popup "Condu … is out" leads to a page in the
  island with up to three lines and the button that installs it; Settings, General shows them too. They come signed
  in the updates' file, in all twelve languages. You will see it with the update after this one.
- **The guide shows Settings in pictures,** page by page, and the first start.
- **The documents, read against the code:** lines left behind since 0.1.0 are corrected, and what
  was told in two places is told in one. The long ones are shorter, and what is history has moved to
  `docs/archive`. The analysis of the source project is gone: its work is done.

### Changed

- "Condu … is out" comes once for each version, not every day.
- **Settings, drawn anew.** The window has boxes in place of one long list, is light or dark as the
  Mac is, and has seven pages in its list in place of fourteen.
- **Settings, Island** shows the island itself, open or closed: it follows a slider while that is
  dragged. The sets of colours are there to click, and the sizes stand folded under "Fine tuning",
  with a button that puts them back.
- **Settings, Tabs** has the island's own row of signs at its top; a click on one shows what that tab
  can be set to. The song's title and the thin line went to Music, the daily wallpaper to
  Wallpapers, the popup for a new notification to Notifications.
- **Settings, Keys and help:** every key on one page. The two that work in every app are changed by
  pressing the new ones, not by writing "ctrl+shift+4"; what can't be one is refused with the
  reason, and the old one holds. The capsule icon's menu leads there, and the page to the guide.
- **Settings, About Condu** has what was on "What's new" and on "Data & about", and a button that puts
  all settings back. It asks once more, keeps the old ones as `config before.toml`, and leaves
  the clipboard's alone, so its history isn't cut.
- A size that does nothing on this Mac is no longer offered, and times are in seconds.
- **Settings, Permissions** says what Accessibility is for in two short sentences, not a paragraph.
- **The window of `Condu.dmg`** shows what to do: Condu, an arrow, and the Applications folder, large,
  on petrol.

### Tried by hand

- The new Settings window, all seven pages, on 1 January 2027 on a MacBook Air with macOS
  27.3.1 (`YA-1` to `YA-4`, `YA-6` to `YA-10`), and going through it with the keyboard. Left: VoiceOver (`YA-5`).
- The greeting at the first start and the choice of tabs, left without an answer, started anew and answered, and the
  greeting let go by: it went after a minute, and the page was still there. On 1 January 2027 on macOS 27.3.1
  (`YA-12` to `YA-14`). Left: the page about a newer Condu, which needs a real one (`YA-15`).
- The window of a `Condu.dmg` put together by hand as `make package` does it, in the Mac's light and
  dark, on 1 January 2027 on macOS 27.3.1 (`YA-11`). `make package` itself has not made one yet.
- The update from 0.2.0 to the released 0.3.0, on 31 December 2026 in Applications on macOS 27.3.1:
  "Condu 0.3.0 is installed" came, and a click opened "What's new".

## [0.3.0] - 2026-12-31

Condu has a look of its own now, and is easier on the battery.

![The island opens out of the notch, goes through six tabs and closes over a song](https://raw.githubusercontent.com/enesonmez/condu/main/docs/pictures/tour.gif)

- **A new look in every tab.** One big fact at the left, the rest beside it: the next event, the tasks due today, the processors' share, the song with its cover. Lime on petrol are Condu's colours, and there is a new icon.
- **All fifteen tabs beside the notch,** one click each. Rest the pointer on one and it says its name.
- **The island's lower edge shows how far something is:** a song, a timer, the last hour before an event, a conversion, a wallpaper on its way. In the Music tab, drag along it to move in the song.
- **The closed island counts down** to your next event or reminder in the last hour before it.
- **Nothing is deleted by one wrong click.** Notes and the clipboard's history ask once more.
- **What's new, in Condu itself.** After an update the island says so once; a click opens a short list, and Settings keeps it.
- **Less work for your Mac.** The open Task Manager takes about two fifths less, lists scroll with far less work, and while the display sleeps Condu hardly wakes the Mac at all.
- **Mended:** ⌘Z in Notes could end Condu; a reminder was counted twice; the pointer on a reminder opened the tab last used, not the Calendar; the first press of a player's button held the island up; the pointer stayed a text pointer after a text field.

**If you update:** the colours you picked stay. If you never picked any, Condu turns from black or glass to petrol; "Black" and "Glass" are still in Settings, Look. Your data stays as it is.

**Update:** in Condu, Settings, General, press "Look now", then "Install and restart".

**Install:** open `Condu.dmg` and drag Condu to Applications. It needs a Mac with Apple silicon and macOS 12 or later, and is signed and checked by Apple. Every macOS permission is optional.

**Good to know**

- An open island now closes when the Mac is locked or its display goes to sleep. A popup that waits is shown when you are back.
- It was used by hand on one MacBook Air with macOS 27.3.1. Nobody has started Condu on macOS 12 to 15 yet.
- VoiceOver can't read the island yet.

[What works and what is not proven yet](https://github.com/enesonmez/condu/blob/main/docs/STATUS.md) · [Report a problem](https://github.com/enesonmez/condu/issues)

## [Before 0.3.0]

What was done since 0.2.0, in full. It has a heading of its own so that the
release's page on GitHub shows only the above.

### Changed: a look of Condu's own

- **The open island** is wider and lower, and all tabs stand beside the notch, one click
  each. The pointer on one shows its name; an orange dot says something is new. A size
  set in `config.toml` stays.
- **The island's lower edge** shows how far the song or the timer is, open and closed. In
  the Music tab it is the seek line.
- **Lime on petrol** for whoever has picked no colours, in place of cyan on black or
  glass. `theme = "auto"` in an older file means the same. The Light colours have an
  accent that can be read on white.
- **Music:** the cover fills the island's left side, the title is large, the album shows
  while it is paused, and with nothing playing a button opens the player.
- **Calendar:** what comes next stands large at the left, and in the last hour before it the
  minutes are counted down, on the island's edge too. The day has a column of its own, and a
  free day leads to the calendars that can be followed.
- **Todo:** the number of tasks due today can be read from afar; late ones are orange.
- **Widgets:** the temperature, the drives and the timer's time without boxes around them. A timer
  that has ended turns orange, and "5 more min" starts it again.
- **Quick Controls:** round buttons, with an arrow on those that open System Settings, and a
  volume bar as thick as a finger.
- **Notifications:** their number at the left, one row for each. The bell and the × show under
  the pointer.
- **Clipboard:** cards side by side, with pictures large enough to know them by; what was
  searched for is marked.
- **File shelf:** larger files, their number at the left, and "Drop here" while something is held
  over it.
- **Tools:** a place to drop files on, the percent large and on the island's edge, and the last
  three screenshots.
- **Search:** what is typed stands large, a sum's answer larger, and it says so when nothing on
  this Mac goes by a name. Copying an answer says "Copied", as the clipboard does.
- **Notes:** a note's first line is its title and looks like one; "Saved by itself" shows once it is.
- **AI:** larger pictures; the one under the pointer lights up.
- **Task Manager:** the processors' share large, with one graph in place of four small ones;
  memory, disks and network as numbers. A bar for each app.
- **Screen time:** today beside yesterday, and wider bars for the days.
- **Wallpapers:** the picture under the pointer, or on the desktop, stands large at the left. One
  click still changes the wallpaper. While the picture is fetched, the island's edge and a percentage
  show how much of it is here.
- **The closed island** counts down the last hour before an event or a reminder, with its name
  where the song's title has room too. Whoever wants a line or nothing there keeps that, and a
  song or a timer comes first. While the menu bar needs the room beside the notch, the edge of a
  song or a timer stays below it. The count of what is unread is orange.
- **What opens by itself:** a round sign in the accent colour. Before an event the edge and the
  words say how long it still is; a timer that has ended is orange.
- **Before a note is deleted or the clipboard's history cleared,** Condu asks once more, as it does for
  Screen time and the Notifications. Left alone, the question goes after three seconds.
- **Names for seven signs** (a new picture every day, mute an app, follow a calendar, pinned, clear,
  eject, the screenshots' folder), when the pointer has rested on them for half a second. Beside
  the Search tab's name stands the key that opens it.
- **After an update** the island says once that it is installed, and a click opens the new page
  "What's new" in Settings. Its lines come with the app, so nothing is asked of the internet. Whoever
  has just got Condu isn't told, nor is anybody of a version that only mends things.
- **A new icon.**
- **Quicker:** scrolling a list takes much less of the processor than in 0.2.0 (Search a quarter, Wallpapers
  less than half), and Quick Controls no longer holds the island up for some 90 ms while it opens
  ([docs/footprint.md](docs/footprint.md), in Turkish).
- **Easier on the battery:** the open Task Manager takes about two fifths less, and nothing is drawn for a wheel
  that moves nothing. While the displays sleep, or another user is at the Mac, Condu wakes it some 0.2 times a second
  in place of 1.8. An open island closes then, and when the Mac is locked.

### Fixed

- The pointer stayed a text pointer after leaving a text field, or when the field went away
  under it.
- Small text on two lines could lose its second one.
- Texts and symbols in a list still jumped a little when it came to rest.
- A picture too large for the clipboard's history was read four times, some 60 ms each on the main thread, and
  then not kept.
- The first press of a player's button, or of Dark mode, held the island up for a moment
  (some 40 to 80 ms), and a player that didn't answer for up to two seconds.
- A reminder was counted twice on the closed island, by the Calendar and by the Notifications.
- ⌘Z after another note was opened, one was deleted or another tab was shown could end Condu.
- The pointer resting on a popup opened the island on the tab last used, before a click could lead where the
  popup says. Now it opens the tab the popup is about; one that leads to Settings waits for the click, and
  stays while the pointer is on it.
- With a mouse connected, an empty scroll bar stood in the Settings window as a pale strip beside
  the list of pages, though there was nothing to scroll.

### Tried by hand

- The new look, tab by tab, on 30 and 31 December 2026 on a MacBook Air with macOS 27.3.1
  (`YG-1` to `YG-33`, `YG-34` to `YG-37`). What came up was put right on the way: the text
  pointer, ⌘Z in Notes, the large picture in Wallpapers, a countdown that ended before the
  reminder came, a reminder that counted twice, and texts that jumped as a list came to rest.
- The update from 0.2.0 in Applications to a first 0.3.0, which was on GitHub for less than half an hour on
  31 December 2026 and was taken back: found, put in place and started again, and the island said so. A click
  on that opened the wrong place, which is put right in this one.
- The first real update, from 0.1.0 to 0.2.0 in Applications on macOS 27.3.1: found
  by "Look now", put in place and started again in some ten seconds. macOS
  asked nothing, the data and the Accessibility permission stayed, and the calendars
  opened without "Unlock…" (`GN-8`, `GU-2`, `GU-3`). The documents had said otherwise.

## [0.2.0] - 2026-12-30

Condu gets along with macOS 27: the closed island makes room for the menu bar's icons there too.

- **The menu bar stays free on macOS 27.** macOS no longer tells every app where the icons are, so 0.1.0 covered them when there were many. With the Accessibility permission Condu now makes room within a second.
- **Without that permission** the island rests as a thin line on macOS 27, on a notch no wider than the notch. You can still choose the clock in Settings, Look. While music or a timer runs the island is wider and may cover icons.
- **What the permission is for** is now said in Settings, Permissions. macOS 27.3 calls it "System & App Protection Override" and warns of everything it could allow. Condu uses it for the volume keys, Caps Lock and the menu bar, and nothing it sees with it is kept or sent.
- **⌘, ⇧ and Caps Lock no longer pass through Condu** on their way to the app in front. It only listens for Caps Lock, and only while its popup is switched on.
- **Scrolling costs less** in the see-through colours, "Wallpaper" and "Glass" among them.
- **macOS 12 or later is needed now.** On macOS 11, 0.1.0 goes on working.

**Update:** in Condu, Settings, General, press "Look now", then "Install and restart". It is the first update there is; should it fail, nothing is changed, and you can install the new version as below.

**Install:** open `Condu.dmg` and drag Condu to Applications. It needs a Mac with Apple silicon and macOS 12 or later, and is signed and checked by Apple. Every macOS permission is optional.

**Good to know**

- On macOS 27.3 Condu is listed in macOS' own indicator in the menu bar for as long as it has the Accessibility permission. [What that means](https://github.com/enesonmez/condu/blob/main/docs/GUIDE.md#permissions).
- The new parts were used by hand on macOS 27.3.1 with one screen only. Nobody has started Condu on macOS 12 to 15 yet.
- With a long menu in front, as in Chrome, the island steps back to the notch, and what plays isn't shown meanwhile.
- VoiceOver can't read the island yet.

[What works and what is not proven yet](https://github.com/enesonmez/condu/blob/main/docs/STATUS.md) · [Report a problem](https://github.com/enesonmez/condu/issues)

## [Before 0.2.0]

What was done since 0.1.0, in full. It has a heading of its own so that the
release's page on GitHub shows only the above.

### Changed

- Condu needs macOS 12 (Monterey) or later, no longer macOS 11: Xcode 27 builds for
  nothing older, and every Mac with Apple silicon can run it
  ([ADR 0011](docs/adr/0011-macos-12.md), in Turkish). On macOS 11, 0.1.0 stays and goes on working.
- On macOS 27.3 Settings calls the Accessibility permission by its new name,
  System & App Protection Override.
- The README is a short front page with a button that downloads Condu at once. What
  it said in full is in [docs/GUIDE.md](docs/GUIDE.md) and
  [docs/STATUS.md](docs/STATUS.md).
- The `.dmg` is called `Condu.dmg` in every release.

### Fixed: Condu stood in the way of more keys than it takes

- Caps Lock and the other modifier keys came through the same event tap as the
  volume keys, one that can take events. They now have one of their own that only
  listens, and is there only while the Caps Lock popup is switched on. Tried by hand on macOS 27.3.1: the volume keys and Caps Lock show their
  popups as before.
- **Not fixed by it:** macOS 27.3 shows in the menu bar which apps use the
  Accessibility permission, and Condu stays in that list for as long as it has it:
  for the events it passes on (macOS sends one of the media keys' kind with every
  mouse click), for listening, and for looking where menus are. Seen on 29 December
  2026 with the volume keys left to macOS. macOS' log tells only of the first.
- With the permission given for some apps only, which macOS 27.3 allows, macOS
  says "allowed" too. Condu now asks whether it is for all apps before it puts
  anything in the way of the keys.
- Tried by hand on 27.3.1 with Condu running: the permission taken away, both taps
  were gone in under two seconds and no click or key hung; given back, they and the
  room for the icons were there again in under three, without a restart. Not tried: the permission for some
  apps only.

### Fixed: on macOS 27 the closed island covered the menu bar's icons

- Seen on 27.3.1 on 28 December 2026, on two Macs: macOS 27 draws the whole menu bar
  as one window, so Condu saw no icon in the list of windows and covered them, and
  macOS' indicator for apps that control others first. With the Accessibility
  permission Condu now asks who draws the bar from where on it is in use, and steps
  back to the notch. Measured there: right to the point, 20 to 49 ms in the
  background. Tried with four and with fourteen icons more
  (`MC-5`): the indicator and macOS' button for more icons stay free, and the clock
  comes back when the icons go.
- It also has macOS tell when something in the bar moves, so an icon that comes while
  you stay in the same app is made room for within a second. Condu's processor use at
  rest stayed at 0.1%; with an icon that changed its width every second it was 0.7%.
- **Without the permission** Condu can't know, so on macOS 27 the island then rests as
  the thin line: `[island] idle` has a new default, `auto`. A clock you chose yourself
  stays, and then it may cover the icons, as music and a timer still do.
- Settings, Permissions says below Accessibility what Condu does with it and what
  not: macOS 27.3 has the user confirm everything the permission could allow.
- The unchanged code passed on 27.3.1: 855 unit and drawing tests, 88 end to end.

### Fixed: the ground of a see-through island was blended at every draw

- Seen on 29 December 2026 as Condu's own line in the Task Manager going up while the list was
  scrolled: two fifths of a draw went into filling the island's shape over nothing.
  It is written now, not blended: the picture is the same to one step in 255 at its
  edges, for 40% fewer instructions ([footprint.md](docs/footprint.md), in Turkish).

### Fixed: a build with Xcode 27 passed for one made for macOS 12

- SwiftPM wrote the oldest macOS where the SDK's number belongs, and macOS gave the
  Settings window the look of old apps. `scripts/build-app.sh` writes the right number,
  and `make compat` looks at it. 0.1.0 was built with Xcode 26 and is not affected.

### Tried by hand: the first release

On 27 December 2026, by the user, on the Mac Condu is made on. The `.dmg` of 0.1.0
was downloaded with a browser and dragged to Applications; macOS asked only
whether to open an app from the internet. "Look now" worked with the real
address. Every macOS permission had to be given once more: the copy before was
signed with another certificate. Not tried: the `.zip`, a Mac that never had
Condu, and an update.

## [0.1.0] - 2026-12-27

The first version of Condu: a Dynamic Island for the Mac's notch. Point at the top of the screen and it opens into a row of tabs.

- **Fifteen tabs:** Music, Search, AI, Calendar, Todo, Notes, Widgets, Wallpapers, File shelf, Task Manager, Screen time, Clipboard, Notifications, Quick Controls and Tools.
- **Popups** for the volume, the microphone, the charger, Caps Lock, Bluetooth, Wi-Fi and new notifications.
- **Private and small:** no account, no tracking, about 3 MB, 12 languages. It goes online only [for what you ask for](https://github.com/enesonmez/condu#what-goes-online).

**Install:** open `Condu-0.1.0.dmg` and drag Condu to Applications. It needs a Mac with Apple silicon and macOS 11 or later, and is signed and checked by Apple. Every macOS permission is optional. To hear of new versions, switch on "Look for updates" in Settings, General.

**Good to know**

- It was used by hand on macOS 26 and 27 only, not yet on macOS 11 to 15.
- VoiceOver can't read the island yet.
- Much of the wording in ten of the languages comes from a language model, and no native speaker has read it yet.
- Spreadsheets and presentations are converted only if LibreOffice is installed.

[What works and what is not proven yet](https://github.com/enesonmez/condu#status) · [Report a problem](https://github.com/enesonmez/condu/issues)

## [Before 0.1.0]

What was done on the way to the first version is in
[its own page](docs/archive/CHANGELOG-before-0.1.0.md).
