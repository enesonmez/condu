# Changelog

This file follows the [Keep a Changelog](https://keepachangelog.com/en/1.1.0/)
layout; version numbers follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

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
  was told in two places is told in one.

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

What was done on the way to the first version, the latest at the top. It has a
heading of its own so that the release's page on GitHub shows only the above.

### Added: the updates' key and address, and a package Apple has checked

On 27 December 2026. The program now holds the public half of the key its updates
are signed with, and looks on this project's GitHub releases, still only if the
switch is on or "Look now" is pressed. There is no release there yet. `make
package` was run with a real "Developer ID Application" certificate for the first
time: Apple's notary took the `.zip` after about 25 minutes and the `.dmg` after
about one, and `spctl` takes copies marked as downloaded. Not tried: a copy that
was really downloaded, and another Mac.

### Added: a symbol beside "Pause the island"

On 27 December 2026, asked for by the user: a pause symbol in the menu, and a play
symbol beside "Show the island again" while it is paused.

### Fixed: a song that played already did not show after a restart

Found by hand by the user on 27 December 2026: Condu restarted while a song
played, and the closed island showed no cover, title or bars until the next song.
A player sends its notice only when something changes. Condu now asks the players
that run once when it starts, if it may; macOS is never made to ask. Tried by
hand the same day.

### Fixed: "More Wi-Fi settings" on macOS 11 and 12

On 27 December 2026. It used the address of macOS 13 there, though Search had the
older one all along; both take it from the same table now. Found by reading: it
was not tried on such a Mac. Three more values that stood in two places (the
largest picture kept, the least open width, the name of `controls.json`) have one
home, and what nobody used is gone.

### Changed: a Spotify cover is asked for only when it is new and seen

On 27 December 2026. Every song of an album fetched the same cover again: three
songs, three requests, now one. And with "Stay a thin line while music plays"
the covers were fetched though the closed island shows none; now they come when
the tab is opened. Two tests that failed on the
old code show it, and a third drives the built app. Tried by hand with the real
Spotify the same day: the covers were right, and macOS' log shows twelve
questions to the player and six covers fetched.

### Measured: memory and processor of today's build

On 27 December 2026, a MacBook Air M2: closed 15 MB and 0.1% of one core. The
README has a Performance section now, and no longer says that this was never
measured.

### Fixed: what the review of 26 December found

Every fault was shown first, by a failing test or a measurement, and every fix
was taken out again once to see its test fail.

- Files: the gate judged `<link>/../name` as if the link were a folder of
  Condu's own; it now goes up from where the link leads, as macOS does. Nothing
  in Condu builds such a path.
- Files: a result of several files that did not fit on another disk (the pages
  of a PDF on a full stick) left a folder with some of them. It leaves nothing.
- Tools: a scan of several pages (TIFF) became a PDF or a picture of its first
  page only, and Condu said "Converted". All pages are kept.
- Tools: a long text took minutes to become a PDF (1,633 pages 111 s, now 3 s),
  and beyond 3,000 pages the rest was left out without a word. It is laid out
  in one go, and a longer one is refused with the reason.
- Island: a popup, or the clock coming back, that grew under a pointer lying
  still opened the whole island over the window the user was in. It opens once
  the pointer moves on it; come from another screen to a waiting pointer it opens
  as before. (The first try missed that macOS itself says "entered" to a pointer
  that never moved: found by hand by the user the same day.)
- Island: right after it closed, a pointer going to where it had been open opened
  it again (found by hand by the user on 26 December 2026). Its window stays that
  large for a third of a second after it looks closed. What counts now is where
  the island is.
- Island: text a program types and enters in one go stayed in the field, and a
  second Return added the task again.
- Settings: with a config.toml that can be read but not written (a link into the
  user's own files) every switch went back without a word. Settings and the tab
  say so.
- Keys: a letter in a key ("cmd+shift+z") was looked for where an American
  keyboard has it, so a German one gave the key marked Y. It is the key with
  that letter now, on any layout.
- Notes, Todo, Calendar: what could not be written (a full disk) was gone after
  a restart, and nobody was told. It is said once and tried again when the tab
  closes and when Condu quits.
- Todo: every task was drawn, seen or not. Scrolling 300 of them took 5.4 billion
  instructions a second, now 0.9.
- Clipboard: a picture written just before Condu was ended by force stayed for
  good, and the bin did not know it. The next start takes it away.
- Clipboard: a letter typed into the search took 130 ms with 200 texts of 20,000
  letters in the history, now 33.
- Wallpapers: a click waited until every small card of the section was there, and
  so did the next section. Both come first now. "A new wallpaper every day"
  switched off, or to another section, while the picture was on its way is
  heeded. While an app is in full screen no service is asked, and a picture that
  did not arrive is not asked for at every change of Space.
- Widgets: with the island open on another tab, any changed setting asked for the
  weather. Only the open Widgets tab does.
- Wallpapers: the switch in Settings says that a wallpaper that moves can't be
  brought back; the tab always did.
- Calendar: after a change of the time zone followed events kept the old clock
  for up to half an hour.
- Calendar: a calendar that did not answer at the start showed nothing for half
  an hour. It is asked again after a minute, up to five times.
- Quick Controls: with the charger popup switched off every opening left a port
  of macOS' behind.
- Tests for four things that only the code said so far: a program that does not
  listen is ended, the second look at an update, a torn Notification Centre file,
  and a clipboard history switched off while it runs.
- Gone: two icons and four parameters nobody used.
- Tried by hand the same day: the island and the pointer (`IN-1`, `IN-7`), a scan
  of four pages and texts of 1,225 and more than 3,000 pages (`IN-2`, `IN-3`),
  "every day" switched off at once (`IN-4`), another time zone (`IN-5`), a task
  typed and entered in one go (`IN-6`) and a second screen (`IN-8`). Not yet: `IN-9`
  in docs/TEST-PLANI.md, which needs the first look of a day. After this:
  `make test` 852 tests in 106 suites, `make e2e` 86 in 11.

### Fixed: a screen connected later kept an old picture of the day

- The new wallpaper went up at midnight while the second screen was not connected.
  Connected again, it showed the picture of days ago that macOS remembered for
  it, until the next midnight (seen by the user on 2026-12-26). Condu put the
  picture only on the screens that were there, and looked no further once it was
  up. The old picture's file was gone by then as well: only what a connected
  screen shows is kept beyond the 12 newest.
- When screens come or go, and at every look there was already, a screen that
  still shows an older picture of Condu's gets the picture of the day. One that
  shows a picture of the user's own is left alone, and so are all once the user
  has picked another picture that day. An older picture on another Space is
  replaced in the same way when a look finds that Space in front.
- Tried by hand the same day (`AG-14`): the second screen, connected again, got
  the picture of the day within seconds. After this: `make test` 823 tests in
  105 suites, `make e2e` 83 in 11.

### Changed: a copied picture takes a quarter less memory on its way into the history

- A picture a native app copies arrives as TIFF only, and while Condu made the
  PNG it keeps, the TIFF's bytes, the unpacked picture and the PNG were all in
  memory at once: 172 MB for a 12-megapixel photo (`docs/footprint.md`).
- The TIFF's bytes now go into a file in a work folder first and out of Condu's
  hands; the PNG is made from that file, and the folder is removed. Measured in
  the app, twice each: 40 MB before and 32 MB after for 1920 by 1080, 84 and
  63 MB for a Retina screen, 172 and 126 MB for a 12-megapixel photo, 194 and
  138 MB for 5120 by 2880. The PNG that is kept is the same.
- What stays: the reading itself takes twice the picture's bytes for a moment,
  and one copy is held by macOS for as long as the picture is on the clipboard.
  Tried by hand the same day (`YS-11`): a picture copied in a native app shows
  in the Clipboard tab and can be copied back. After this: `make test` 821
  tests in 105 suites, `make e2e` 83 in 11.

### Changed: scrolling a list draws half as often

- Scrolling the Task Manager's list, Condu's own row jumped to 7 or 8% at every
  scroll (seen by the user on 2026-12-26). It was not the reading of the
  processes, as it looked: while the list moved, 84% of the time went into
  drawing and 8% into reading. Every turn of the wheel asked for a draw of its
  own beside the frames the gliding list draws anyway, and in that draw the list
  had not even moved: up to 120 draws a second.
- While frames are drawn, a draw that is asked for now rides on the next one: 60
  a second, whatever the wheel does. Symbols are drawn once in their colour and
  kept as pictures (the tab row alone shows fifteen at every draw), and the
  Task Manager sorts its list once for a look, not at every draw.
- Measured by the instructions executed in six seconds of scrolling, the
  processes really read, four runs before and three after
  (`docs/footprint.md`): 354 to 720 draws and 11.8 to 23.5 billion before, 361
  draws and 9.8 to 10.1 billion after; a draw takes 27 million instead of 33.
- Tried by hand the same day (`GY-7`): the list glides smoothly, the jump in
  Condu's own row is small, and the symbols look and light up as before. After
  this: `make test` 821 tests in 105 suites, `make e2e` 83 in 11.

### Changed: the Task Manager measures once the island has opened

- Opened on the Task Manager, the island showed Condu's own row at 5 to 6%, then
  1 to 2%, then 0.4 to 0.5% (seen by the user on 2026-12-26). The first two were
  the opening itself, which Condu draws: the first look at the Mac was taken the
  moment the tab opened, the second 0.3 s later, in the middle of the movement.
- The first look now waits until the island stands at its size (the tab asks
  every tenth of a second), so the first numbers are about the Mac. Measured
  with the processes really read, eight openings each (`docs/footprint.md`):
  Condu's own row read 1.6 to 3.2% and then 0.5 to 1.0% before, 0.5 to 0.9% and
  then 0.2 to 0.5% after. The list fills about half a second later.
- A test caught the first try: a tab is told that it opened before the island
  sets out, so the island looked as if it stood still. Tried by hand the same
  day (`GY-6`). After this: `make test` 819 tests in 105 suites, `make e2e` 83
  in 11.

### Changed: the open island takes half the memory on a Retina screen

- With the Task Manager open Condu's own row read 70 to 80 MB on the built-in
  screen and 50 to 60 MB on an external one (seen by the user on 2026-12-25).
  The difference is not Condu's: for a view that is drawn often macOS keeps the
  buffers of its accelerated drawing, on a Retina screen only (20 MB and 5 MB of
  49 MB there, nothing of 22 MB on the 1080p screen).
- The island is now drawn into surfaces of its own, which its layer shows;
  AppKit's own way stays as the way out should no surface be made. A draw never
  goes into a surface on its way to the screen. The first try took two blindly
  in turn and flickered, as the user saw at once: while something moved, four
  draws in five (317 of 386) went into a surface the window server still held.
  Now none does (0 of 772), with four surfaces at most while something moves.
  And while the island opens, the tab's picture is no longer drawn into the
  canvas in every frame but shown by a layer above it, which the window server
  fades in and cuts to the island's shape: drawn by Condu itself that alone took
  0.25 s of an opening.
- Measured on the one Mac, the commit before and this one in turn, four runs
  each (`docs/footprint.md`): with the Task Manager open 52 MB before and 26 MB
  after, the highest value in a run 78 to 79 MB and 48 to 49 MB. Processor time
  went down as well or stayed: at rest 2.8% and 2.3% of one core, an opening
  0.21 s and 0.17 s, a list gliding 0.35 s and 0.29 s.
- Tried by hand on 2026-12-26, on the built-in screen (`GN-17`): no flicker
  when it opens and closes, the Task Manager's list glides without jitter and
  stays where the scroll ends. Read back from a window made for it, what the
  layer shows is the direct drawing but for 10 of 255 at most (12 on the 1080p
  screen); that reading back did not show the flicker when it was there. Not
  measured or seen: an external screen, where there was nothing to gain, and
  macOS 11 to 15. After this: `make test` 818 tests in 105 suites, `make e2e` 82
  in 11; the app now links 51 public libraries (IOSurface is the new one).

### Changed: opening the island takes a third less processor time

- Looked at again on 2026-12-25 what a user had reported (below): right after
  an opening with its animation, Condu's own row in the Task Manager read about
  5%, then 1.5 to 1.9%, then 0.3% of the Mac. The first two readings are the
  opening itself: the tab was drawn anew in each of its some 34 frames.
- While the island moves to its size, the tab is now drawn once into a picture
  and the frames show that. It is drawn again when it asks for it, when the
  pointer comes onto something else, and in every frame while it moves itself (a
  list gliding). At its size, while closing and in popups nothing changed.
- Measured on the one Mac, five openings a run, four runs each
  (`docs/footprint.md`): 0.25 to 0.26 s of processor time before and 0.17 s
  after on Notes, 0.31 to 0.33 s before and 0.20 s after on the Task Manager.
  Not drawing the tab at all in those frames would take 0.06 s; what is left is
  showing the picture in each frame.
- Tried by hand the same day (`GN-16`): the text keeps its place and weight
  when the last frame gives way to the tab itself, a button under the pointer
  lights up while it opens, and what is typed into Search at once arrives. A
  window made for it had shown the picture and the drawing 9 of 255 apart at
  most. After this: `make test` 817 tests in 105 suites, `make e2e` 81 in 11.
- Memory did not change with it, nor over the eight days before: seven builds
  through one scenario are in `docs/footprint.md`.

### Changed: the Task Manager asks macOS about the apps less often

- A user on macOS 14 reported on 2026-12-25 that Condu's own row in the Task
  Manager showed 126 MB and 2.4%. Measured the same day on the one Mac
  (`docs/footprint.md`): with the tab open and the processes really read, 51 to
  54 MB and 2.6% of one core, and about 0.3 s of processor time in the second
  the island opens. The 126 MB did not show.
- Every look asked macOS for the name of each running app. That kept macOS'
  `launchservicesd` busy for 0.19 s in 40 s. The names are now asked for when
  the tab opens, when other apps run than at the look before, and every five
  seconds: 0.04 to 0.05 s in 40 s. Condu's own processor time did not change
  with it (2.57 and 2.61% before, 2.59 and 2.49% after); it goes to reading
  the processes and to drawing.
- An app that comes to the Dock a moment after it starts may get its × up to
  five seconds later. Tried by hand the same day (`GY-5`): an app opened while
  the tab is open comes into the list with its name and its ×, and leaves it
  when quit. After this: `make test` 815 tests in 105 suites, `make e2e` 80 in
  11.

### Fixed: ⌥Space opened another app's window together with Search

- With Google's Gemini open, which has the same key, ⌥Space opened both and
  Gemini took the keyboard (seen by hand on 2026-12-24). macOS tells every app that
  asked for a combination and refuses none of them, so Condu could not know. It
  now asks for its keys for itself alone (`kEventHotKeyExclusive`): while Condu
  runs the other app doesn't hear them, and when another app holds one that way,
  the island says that the key doesn't work, which until now never happened.
- Tried by hand with Gemini the same day (`YS-10`): the key opens Search alone,
  and Gemini again once Condu has quit. After this: `make test` 813 tests in 105
  suites, `make e2e` 80 in 11.

### Fixed: Condu did not start at login once the copy that was switched on was gone

- Seen by hand on 2026-12-24 after a restart: Condu stood in macOS' list without
  its icon and did not start. macOS keeps the place of the copy that was switched
  on, and that folder had been deleted. The same would happen to anybody who
  switches it on in Downloads and later opens another copy from Applications. Now
  the copy that runs tells macOS its place at every start, as long as macOS still
  starts it: who switched it off in System Settings is left alone.
- Tried by hand the same day, with a second restart (`GN-15`). After this:
  `make test` 812 tests in 105 suites, `make e2e` 80 in 11.

### Tried: a second screen, without a notch

- By hand on 2026-12-24, on an external 1920 × 1080 display plugged in while Condu
  ran: the island follows the pointer (`KD-1`), goes between its sizes (`CZ-2`),
  makes room for long menus (`MC-4`) and, floating, stays below the menu bar
  (`CZ-1`). Picked in Settings, the display keeps the island also after it was
  unplugged, plugged into the other port, and after a restart (`GN-12`): macOS
  gave it the same number each time.

### Fixed: the island stood still while a player was asked what it plays

- At every new song Condu puts ten questions to the player, and Spotify answers
  about one a frame. Condu waited for that where it draws: 139 to 175 ms each of
  the 18 times in macOS' log of 2026-12-24, twice when a song was skipped, and up
  to two seconds with a player that hangs. The questions are now sent as plain Apple
  events and waited for in the background; to the player they are the same.
- An answer that a notice or a button has overtaken is dropped and asked for
  again, so a song paused meanwhile stays paused.
- Tried by hand with Spotify and Apple's Music the same day (`MZ-10`): in macOS'
  log none of their answers was waited for on the main thread. After this:
  `make test` 812 tests in 105 suites, `make e2e` 80 in 11.

### Tried: macOS 27, and a night

- A second person ran every test on macOS 27 (unit, drawing and end to end) and
  used Condu by hand there (told on 2026-12-24); no fault was reported.
- The weather is fresh after a night's sleep (`GD-4`, the half that was left).
  The same night Condu asked nothing of the internet while the Mac slept, and
  Screen time did not count it.

### Fixed: what the first tests on other versions of macOS found

- A `config.toml` saved with a byte order mark, as some editors do, was not
  read: macOS 26 leaves the mark out by itself, macOS 15 doesn't.
- Four Japanese texts were cut where macOS 15 draws Japanese in a wider font than
  macOS 26 ("Copied" in its popup, for one). They are shorter now.
- In Vietnamese the days under Screen time's bars were cut: a later macOS 26 than
  the one Condu is made on writes "Thứ 2" for "Th 2". Heads of columns say
  "T2" now, as calendars there do.

### Added: what a first release needs

- **How Condu is handed out** is decided: GitHub Releases, signed with a
  Developer ID and checked by Apple, not the Mac App Store
  ([ADR 0010](docs/adr/0010-dagitim.md), in Turkish). `make package` does it once
  there is a certificate; there is none yet, so it was tried with stand-ins for
  Apple's tools only.
- `make release` looks whether everything is in place, runs every test and
  leaves a draft on GitHub. Publishing stays a person's click.
- The rules for version numbers, branches and releases are in
  [CONTRIBUTING.md](CONTRIBUTING.md#releases).
- GitHub runs the build, the gates and `make test` on macOS 15 and 26.

### Fixed: the volume covered the name of headphones that just connected

- A moment after the popup with the name, the volume's took its place (`GD-10`,
  seen by hand on 2026-12-23). macOS sets the new output to a level, and the
  headphones answer with the nearest of their own steps (62.2% for 62.5%), within
  0.25 seconds in each of the four connections in macOS' log. Condu took that for
  a change the user made. What a new output says of its level in its first second
  is no longer shown; the volume keys Condu answers itself show as before.
- Tried by hand the same day. After this: `make test` 811 tests in 105 suites,
  `make e2e` 80 in 11.

### Fixed: the island stayed open after Settings' "Manage…"

- Opened from Settings, Calendar, "Manage…", the island did not close on a click
  back in Settings (`GD-9`, seen by hand on 2026-12-23). It listened for clicks
  in other apps only, and Settings is a window of Condu's own; the pointer had
  never been on the island, so its leaving closed nothing either. Now a click in
  any other window of Condu closes it too.
- Tried by hand the same day. After this: `make test` 810 tests in 105 suites,
  `make e2e` 80 in 11.

### Fixed: a countdown above an hour was cut on the closed island

- Beside a notch "1:15:00" showed as "1:1…" (`GN-14`, seen by hand on
  2026-12-23): the text needs 45.5 pt and has 36. The narrowest closed island
  without a notch cut it too. A countdown that doesn't fit is now drawn smaller
  until it does; the island stays as wide as it was.
- Tried by hand the same day. After this: `make test` 809 tests in 105 suites,
  `make e2e` 80 in 11.

### Added: Phase 6, Completion

At the phase gate (2026-12-23): `make test` 808 tests in 105 suites and `make e2e` 80 tests in 11 suites
passed, none waiting for a permission; nine are skipped unless asked for
(the eight that touch the real services, desktop, volume and screen, and one
that only `make package` runs with a key). 2,896 KB in files
(2,980 KB on disk) of the 10,240 KB allowed; the
executable is 2,175,376 bytes (2,438,208 at the Phase 5 gate); arm64 only, macOS
11.0 and later, 50 public libraries; the forbidden-API scan found nothing; the
language files are eleven with 537 lines each. The package made for
handing out (`make package`, without a signing key) is 1,541,366 bytes as a
`.zip` and 1,618,271 as a `.dmg`.

**The app can now replace itself,** and nothing else of the kind: how, and
what stops a package that is not Condu's, is in
[SECURITY.md](SECURITY.md#updates); why, in
[ADR 0009](docs/adr/0009-kendini-guncelleme.md) (in Turkish). Until the
project has a signing key and a feed address, neither of which exists today,
the updater does nothing at all.

- **Settings has a row for every key of `config.toml`,** or a written reason
  why not; a test holds the two together. New rows: the closed island's size
  and corners, the picked screen, the assistants of the AI tab one by one, the
  apps whose notifications are muted, the weather's position as two numbers,
  "Look for updates" and "Look now". The page "Appearance" is called "Look"
  now, since "Appearance" is the name of macOS' own page. The sliders reach as
  far as the file allows; "Closed width" starts at 110 pt, where the clock
  still fits (the file allowed 80 before; a smaller number there is reported
  and read as 110).
- **Start when I log in** also follows the file when it is edited by hand.
- **Updates.** A feed says which version there is; it and the package are
  signed with a key only the maker has, and the app holds the public half.
  "Look for updates" (off at first) looks a minute after the start and once a
  day and only tells; "Install and restart" fetches, checks and swaps the app
  for the new one in one step, so a power cut leaves either the old or the
  new one whole. `/usr/bin/ditto` is the third program Condu may start, to
  unpack the package.
- **Packaging.** `make package` builds the app without the tests' control
  socket and makes a `.zip` and a `.dmg`; with a key and an address it writes
  the signed feed too. `make update-key` makes the key, once, and only the
  user runs it.
- **The other ten languages** have Condu's own 273 texts (they had only those
  of the source project). A language model wrote them and no native speaker
  has read them. Dates are written as macOS writes them in each language, and
  macOS' pages and permissions are called what macOS calls them. The lines no
  text of Condu uses are gone: 439,288 bytes of language files became
  334,880. `make gates` now stops at a text without its line in any of the
  eleven files, a line without its text, a `{}` lost in translation and a
  line left in English where the language has other letters.
- **Measured** (`make measure`): memory, processor time and wake-ups of the
  closed island, with a tab open and after it. The numbers are in
  [docs/footprint.md](docs/footprint.md) (in Turkish).
- **New tests of the whole app:** behind a fence that ends it at a write
  outside its own folders (`sandbox-exec`), a minute of use with a look at
  what memory is left, a start on the data folder 0.1.0 leaves behind, a save
  on a full disk, and reminders across the four nights a year the clocks
  change.
- **Found by those tests and by two reviews, and fixed, each with a test that
  failed first:**
  - "in 30 minutes" was an hour off, in the Calendar and in Todo, on a night
    the clocks change; in the hour that comes twice the Calendar's timer
    fired without rest until the time came.
  - The weather was not asked for with a position and no place name.
  - Two days of the week had the same two letters over the month in
    Portuguese; five languages wrote dates in a way of Condu's own.
  - The narrowest closed island drew the unread count over the clock, and a
    tall floating island reached below the screen.
  - A picked screen that is not connected showed as a row of letters and
    digits.
  - An update for a newer macOS than this Mac's was put in place; a link
    where the app should be was followed.
- **The gates** stop at eight more file calls by name, at the updater's
  right to its own bundle anywhere but in the updater, at any entitlement
  that weakens the hardened runtime, and at a build older than its source.
- **Left alone:** whether macOS gives a screen another number when its cable
  moves to another port (one screen here; `GN-12`), and a countdown above an
  hour on the closed island beside a notch, which by its measured width would
  be cut (not drawn yet).
- **To try by hand,** in `docs/TEST-PLANI.md`: `GD-4` to `GD-11` except
  `GD-7`, `GN-11`, `GN-12`, `GU-1` to `GU-4`, and the new `GN-13` and `GN-14`.
- **Tried by hand since** (2026-12-23): `GN-11`, `GN-13`, the
  new rows in Settings, the weather by position alone, `GD-5`, `GD-6`,
  `GD-11`, `GD-4` without the night's sleep, and `GN-7` with the `.dmg`: marked as
  downloaded, macOS stopped it and "Open Anyway" opened it.

### Fixed: a copy that reached the clipboard a moment late was never taken

- A picture copied in WhatsApp often did not show in the Clipboard tab until
  it was copied a second or third time (found by hand on 2026-12-23).
  WhatsApp empties the clipboard first and puts the picture there 0.16 to 0.20
  seconds later, without the clipboard's counter changing again: seen in six
  copies with a small watcher that notes only the kinds of data and when they
  come. Condu looks at the counter every 0.7 seconds; when its look fell into
  that gap it found nothing, took the change for seen and never looked again.
- Now a change with nothing to take is looked at three more times before it
  is let go.
- Tried by hand the same day: every copy from WhatsApp arrived. After this:
  `make test` 763 tests in 100 suites.

### Fixed: the findings of the review before Phase 6

The review of 2026-12-23 (quality, memory and processor, security, size) left
twenty findings. Each was first shown to be real, with a test that failed or a
measurement, and only then changed; what could not be shown was left alone.

- **The tests' socket opened on the user's own data.** `--e2e` was taken
  without `--data-dir`: tried with a home of the test's own, the app started in
  the usual data folder, where what is sealed opens with the Keychain's key.
  Now it ends with status 2.
- **The builder's home folder path was in the program** (`#filePath`). The
  fallback to the source's `Resources` is in debug builds only, and
  `make gates` looks for `/Users/` in the built program.
- **In full screen, with the island open on a tab, a volume key did not show
  its level.** The island was hidden but still counted as open: its tab was
  never told it closed (the Task Manager went on measuring), and the level was
  dropped. Whatever hides the island closes it now; the level shows alone and
  goes, and leaving full screen brings the island back closed.
- **`collapse_delay_ms = 0` kept the main thread busy** while a field held the
  island open: 22,217 looks in 0.8 seconds, now one every half second.
- **Weather:** after a night's sleep yesterday's weather stood as "now" (its
  age was counted by a clock that stops while the Mac sleeps); a clock set
  back stopped it for a day.
- **Search:** with the default height ↓ moved the selection out of sight (the
  list was taken to be 160 points high, it is 88 with nothing typed); a click
  could open the row that files arriving meanwhile had pushed under it.
- **A half-written task or reminder** was emptied whenever the island closed.
- **Dragged files:** the green plus showed for files no tab takes; the island
  stayed open after files only passed over it.
- **A refused key was never tried again,** so Search's key did nothing until
  a restart after the screenshot's key had made room; two keys could not
  change places in one edit.
- **The file shelf asked the disk on the main thread,** where a network
  share that is away holds the island up. It looks in the background now,
  and its buttons name their file, not its place in the list.
- **Lyrics** (when switched on) were asked for at every song with the island
  closed; now only while the Music tab is open.
- **Calendars:** 20,000 events with a rule that never matches took 40.9
  seconds every half hour, now 1.1; a time zone name of 100,000 slashes took
  2.7 seconds, now 0.07 for four times as many; the month's marks took 5 to 7
  ms a draw with 20,000 events, now 0.2; an 8.2 MB file is read in 0.57
  seconds instead of 1.2.
- **Drawing:** a text of a million letters took 1.4 to 2.1 seconds to draw,
  now a millisecond (no more than can show is laid out); searching a clipboard
  history of 200 long texts took 321 ms at every draw, now 0.7; dragging the
  volume read the whole Mac twice a step (about 12 ms), now the volume alone.
- **Memory:** a 14,200 × 14,200 picture given to the converter took 1.7 GB;
  more than 200 million pixels are refused before they are decoded. A copied
  screenshot of 5120 × 2880 took 193 ms and 177 MB to become a TIFF nobody had
  asked for; macOS makes one by itself for an app that wants it (tried on
  macOS 26 only).
- **Smaller ones:** the wallpaper theme could take the colours of a picture
  that was no longer up; a closed Settings window was rebuilt at every change;
  Quick Controls could go on listening with the island paused; a linked file
  went to LibreOffice as a link; a picture service could list any number of
  wallpapers.
- **The gates:** 27 lines that each break a rule were put into the source and
  the scan found none; it finds all of them now. It also refuses an app built
  before the source last changed.
- **Size:** without the list of names a program offers to a linker the app is
  2,947 KB instead of 3,404.
- **The documents** no longer say that the sealing key is bound to this
  device (the login Keychain ignores that), name `fastly.picsum.photos`, and
  say that a program of the user's can replace LibreOffice, which Condu would
  then start. Checking LibreOffice's signature before a start was tried and
  taken out again: done fully it takes 2.5 seconds and refuses a LibreOffice
  with a language pack copied into it.
- Dead code went: the way tabs of a later version were to be added (which
  would not have worked), `.part` files, `Press.clicks`, `Key.char`.
- Left alone because they could not be shown, or the cure was worse: the
  island staying open after "Manage…" in Settings (to try by hand, GD-9), the
  second screen's timer during display sleep (one screen here), Condu reading
  `config.toml` again after its own saves (1 ms each; a check could miss a
  real edit), the clipboard's timer during display sleep. The unused lines of
  the language files (317 of 434 KB) wait for the end of Phase 6, whose
  settings pages will use some of them.
- After this: `make test` 762 tests in 100 suites, `make e2e` 71 in 7. What
  only a person can try is in `docs/TEST-PLANI.md`, GD-1 to GD-11 and YS-9.
- Tried by hand the same day, with this build: the volume's level in full
  screen with the island open before (GD-1), files dragged over it and on, and
  files no tab takes (GD-2), a half-written task and reminder (GD-3), a refused
  key that becomes free (GD-7), and a copied picture pasted into Preview, Mail
  and a browser (YS-9).

### Fixed: what a review before Phase 6 found with new tests

A review of the whole code on 2026-12-23 listed the logic that no test would
catch breaking. The tests written for it found eight faults, fixed with them:

- **Settings could spoil `config.toml`.** An edit was refused only when it
  raised the *number* of problems, and a file that can't be read at all counts
  as one. With one harmless problem already there (an unknown key) and the key
  written as `island.idle = …`, a click in Settings wrote the key a second
  time, and the file was then locked until repaired by hand. Now a result that
  can't be read as a whole is never written.
- **`FileGate.remove` and `move` took Condu's own folders.** A damaged
  `clipboard.json` naming the file `..` would have deleted the whole data
  folder. The two folders themselves are refused now; what is in them is not.
- **A value of the wrong kind became the lowest one allowed:**
  `opacity = "80"` gave 0, `latitude = "x"` gave −90 (the weather of the South
  Pole). It is reported and counts as not set.
- **Text with a Windows line end** (`\r\n`) was written into `config.toml`
  as a raw line break, which the file could not be read with.
- **A calendar title was garbled** when the file's line fold cut a letter in
  two ("Café" came out with two "�"): the lines are joined before the bytes
  are read as text.
- **`--data-dir --settings`** took `--settings` for the folder; the same with
  `--e2e`. An option is no longer taken for a value.
- **Two crashes:** `{-1}` in a language file (a place before the first), and
  a `config.toml` with lists nested thousands deep, which crashed at every
  start. Lists may now be nested 32 deep.
- New tests besides: files kept by today's version still read (fixed texts for
  notes, tasks, the shelf, the countdown, calendars, recents, screen time,
  wallpapers and the kept tab); the cautious defaults one by one; a sealed text
  that is damaged or another key's; a key file that can't be read is not
  replaced; the exact keys of `alt+space` and the others; a key going up goes
  where its press went; every permission button asks once and opens its page
  once refused; the placeholders of all eleven language files; all-day events
  away from UTC, one cancelled time of a series, the days the clocks change;
  an answer longer than allowed that does not say so.
- Three end-to-end tests could not fail for what they name and can now: the
  language test checks a translated word from the built app, the Settings
  test opens every page there is, and the widest island is the exact number.
- After this: `make test` 727 tests in 100 suites, `make e2e` 69 in 7; the
  app's size is unchanged (3,404 KB in files).

### Fixed: closed notifications came back, and the count missed ones read elsewhere

- A notification closed in the Notifications tab came back after Condu was
  quit and opened again (found by hand on 2026-12-21, with Antigravity's):
  which were closed was kept in memory only. Now `notices-closed.json` keeps, for each of the centre's, its number
  and when it came, and nothing it says. The time is there because the centre
  may give a freed number to a new notification. A number is forgotten once
  the centre no longer holds it; a centre that can't be read, or is switched
  off, forgets none.
- One read in its app or in Notification Centre left the list but not the
  count on the closed island, which fell only when the tab was opened (found
  the same day). The count is now the unseen ones still listed.
- Not fixed: Antigravity's were listed although Notification Centre showed
  none, because its notifications are switched off in System Settings and
  macOS keeps them in its file all the same. Leaving out those with `style` 0
  was tried and taken back: Mail's, shown only in Notification Centre, have 0
  too.
- Tried by hand the same day: closed Antigravity notifications stayed closed
  after a restart, and one read in Mail left the count. After this: `make test`
  703 tests in 98 suites, `make e2e` 69 in 7.

### Fixed: a file dropped for the Tools tab went to the File shelf

- With the Tools tab in front, a picture dragged from Finder opened the File
  shelf instead (found by hand on 2026-12-21). The island had closed when the
  pointer went to Finder, and Tools took files only while it was open. Now the
  island decides: the tab in front (the last one open) is asked first, then the
  File shelf. The E2E test dropped files only on an open island; it now closes
  the island first, and failed before the fix.
- After this: `make test` 698 tests in 98 suites, `make e2e` 68 in 7.

### Fixed: the closed island covered the menus of long apps

- With the clock, the closed island is the notch with an ear on each side, and
  in an app with many menus (Chrome, Xcode) the ears covered its last menus; a
  click there opened the island instead of the menu (noticed by hand on
  2026-12-21). It can cover the menu bar's icons too, and the pill without a
  notch does the same. Now, when the menus of the app in front or the icons
  reach under it, the closed island steps back to the notch (without one, to
  the thin line); with music it first drops the title. The icons are seen
  without a permission, the menus only with Accessibility.
- Tried by hand the same day with Chrome and VS Code. At first it stepped back
  in VS Code too, where there was room: the frame macOS gives its last menu
  takes in the room around the name and touched the island's shoulder. Only the
  island's body counts now.
- After this: `make test` 698 tests in 98 suites, `make e2e` 68 in 7.

### Fixed: the picture of the day didn't reach the desktop

- The new wallpaper went up at midnight, but a film was in full screen then
  (found by hand on 2026-12-21). macOS puts a picture only on the Space in front,
  which was the film's own, and dropped it with that Space. The picture of the day
  now waits while an app is in full screen on any screen and goes up when the
  Space in front changes, which leaving full screen is.
- After this: `make test` 695 tests in 98 suites, `make e2e` 67 in 7.

### Fixed: in full screen nobody showed the volume

- With Accessibility and `take_volume_keys` Condu answers the volume keys and
  macOS' own popup stays away, but the island hides for an app in full screen, so
  the level was nowhere (found while watching a film on 2026-12-20). The island now
  shows it there for a moment after a volume or mute key. Nothing else shows there,
  and the island doesn't open.
- The same was so while the island is paused. The keys are macOS' then, with its
  popup.
- An end-to-end test failed now and then: its keys come faster than any keyboard's,
  and macOS then and again makes one step of them for ⌘Z. It allows for that now.
- After this: `make test` 694 tests in 98 suites, `make e2e` 67 in 7.

### Fixed: the closed island was in the screenshots

- Only the open island was closed before a picture was taken, so the closed one
  with its clock was in it (found by hand on 2026-12-20). The whole island
  leaves the screen now until macOS' tool is done, whether a picture was taken
  or not; a popup that comes meanwhile waits.

### Fixed: ⌘C, ⌘V and the like did nothing in Condu's text fields

- Nor did ⌘X, ⌘A, ⌘Z and ⌃⌘Space for emoji, in the island and in Settings (found
  by hand on 2026-12-20, by the emoji). AppKit finds these keys only in an app's
  menu, and Condu, which shows none, had none. It has one now that is never seen.
- macOS' window for emoji belongs to another program and takes the keyboard, so the
  island closed on the way to it. It stays open now while an emoji is picked for
  one of its fields, and the field goes on afterwards. A click anywhere else
  closes it as before.
- After this: `make test` 692 tests in 98 suites, `make e2e` 67 in 7.

### Fixed: "Yours" put up another wallpaper than the user's

- For the wallpapers that move (macOS 14 and later) macOS names one and the same
  file to every app, whichever was chosen. Condu took it for the user's own: the
  card showed macOS' default, and "Yours" put that up (found by hand on 2026-12-20
  with Sonoma Horizon). Which one it was can't be learned from a public call, so:
  the card has no picture, "Yours" opens System Settings, Wallpaper and says why
  (with several screens: for which, the others get theirs back), and changing such a wallpaper takes a second click. The colours of the theme
  "Wallpaper" aren't taken from that file either.
- Four new texts, in Turkish too; the other ten languages follow in Phase 6.
- After this: `make test` 692 tests in 98 suites, `make e2e` 65 in 7.

### Fixed: the Notifications tab opened slowly with some mails in it

- Mails such as OneDrive's fill their preview up with hundreds of letters nobody
  sees. They were drawn with the rest, at every one of the 60 frames a second the
  island takes to open: a preview of 60 letters took 1.2 to 1.9 ms with them and
  0.03 without (found by hand on 2026-12-20). They are taken out as a notification
  is read, and 300 letters of it are kept, not 600; two lines are shown.
- A long text with letters such as "ş" was several times slower to shorten with
  "…" than one without, in every tab. With twenty long Turkish notifications a
  frame of the tab went from 10.9 to 3.1 ms.

### Added: a note when an event starts, and a sound

- An event of a followed calendar was said once, ten minutes before, without a
  sound. It is said when it starts too, and five minutes before if that is switched
  on. These and your own reminders come with a short sound of macOS' own ("Ping"),
  in the moment the popup is seen, once for several that follow each other.
- **Settings, Calendar** has a switch for each: `event_reminders` (as before),
  `event_5_min` (off), `event_start` and `sound` (on) under `[calendar]`. Who had
  switched the note before events off gets the one at the start until that is
  switched off too.
- Four new texts, in Turkish too; the other ten languages follow in Phase 6.
- After this: `make test` 690 tests in 98 suites, `make e2e` 65 in 7.

### Changed: opening the Calendar reads the calendars again

- A followed calendar was read at the start and every half hour only, so an event
  just added showed late, and one less than half an hour off could pass without
  its note. Opening the tab reads them too now, if the last read is five minutes
  old or more.
- After this: `make test` 686 tests in 98 suites, `make e2e` 65 in 7.

### Fixed: the question before Screen time is cleared

- "Clear?" lay over "7 days" where it is a longer word, as in Turkish (found by
  hand on 2026-12-20). It stands alone in its line now for as long as it is asked.

### Changed: the folder for screenshots is picked, not typed

- Settings, Tools has a menu in place of the field: the usual folder, the one that
  was picked, and "Choose a folder…", which opens macOS' own window. A folder Condu
  may not write into (a system folder, the Library) is not taken, and the island
  says so. The key in `config.toml` is as it was.
- After this: `make test` 685 tests in 98 suites, `make e2e` 65 in 7.

### Fixed: the island did not hide for fullscreen apps

- "Hide for fullscreen apps" is on from the start and did nothing on a Mac with a
  notch (found by hand on 2026-12-20): Condu took a screen with a menu bar for one
  without a fullscreen app, and macOS keeps the menu bar's window there in full
  screen too. It goes by the backdrop macOS puts behind a fullscreen app now, which
  also tells two apps side by side. While the island is hidden, ⌥Space does not
  open Search either. Tried by hand: the island goes, and a reminder that waited
  shows on leaving full screen.
- After this: `make test` 681 tests in 98 suites, `make e2e` 64 in 7.

### Fixed: what a first look at the whole code found

The code was read through for the first time (2026-12-20), and what it did wrong
was mended. Nearly every fix has a test that was seen to fail without it; what
only a real screen, sleep or lock can show waits to be tried by hand
(docs/TEST-PLANI.md, `KD-1` to `KD-10`). Tried by hand the same day and working:
searching files by one word and in Turkish, the keyboard and the language in
Settings, a broken `config.toml`, a large copied picture, "Restart Condu".

Lost without a word:

- A note longer than 20,000 characters lost what was written after that. A
  deleted note could come back through a last key in its field.
- A `config.toml` with a letter in an old encoding was taken for empty and
  written over by the next switch, and one forgotten quote put every setting back
  to its default, the clipboard history among them. A file that can't be read as a
  whole now changes nothing and is not written into; Settings says on every page
  what is wrong, and a button in a tab that could change nothing says so. An edit
  is noticed however the editor saves it (nano writes into the file that is there).
- A reminder that came due more than a week before Condu ran again was never said.
- Files on the shelf, and things opened from Search, were forgotten when their
  disk was only unplugged.
- A data file that can't be opened is put aside as `.bad`, not written over.

Condu ended, or could end:

- At every start, on a far too big number in `config.toml`.
- On an impossible number from a music player, the weather service, a calendar's
  repeating rule or a notification's date.
- "Restart Condu" could leave no Condu at all.

Did the wrong thing:

- Search found no file by a single word: Spotlight refuses a question put that
  way, and no test had asked it. Names are found whatever their accents and the dot on
  the i ("iş" finds "İş Bankası"), also in the Task Manager and the clipboard. The
  result you went down to stays selected when files arrive a moment later.
- A reminder that came while an app was full screen or Condu paused did not show
  when that ended; one that came while the Mac was locked was over before anybody
  saw it. Both wait now.
- The island did not follow the pointer to a screen plugged in later, nor between
  two screens of the same size.
- The closed island could show the old time after sleep or after the clock was
  set. Followed calendars are read soon after waking if the last time is half an
  hour ago.
- "in 24 hours" was 9:00 the next day; hours and minutes now count from now.
- A music player that was busy for a moment lost its song on the island. With
  Music and Spotify both open the cover could be missing or the other's, and
  opening the tab could change which of the two showed. Lyrics
  that did not come are asked for again when the tab is opened.
- The weather tile could stay at "Looking outside…" until a restart.
- Settings: the page names stayed in the old language; Tab, a click into another
  field and switches used from the keyboard lost the keyboard; "Look for updates"
  and "Look now" did nothing and are gone until there is an updater.
- Notifications went silent when macOS replaced the file they are read from, and
  after a read that failed old ones counted as new.
- ⌥Space over a full-screen app could take the keyboard later.
- With `keep_private`, a private picture or list of files was kept unsealed. Only
  text is kept now.
- The converter could lose what a quick program said last.

Slower or heavier than it need be:

- The island stood still while a large copied picture was turned into PNG, while
  a network drive out of reach was asked for its size, and while macOS asked
  whether Condu may switch dark mode.
- One PDF of forty 12-megapixel photos took 1,746 MB of memory at its peak; now
  218 MB (measured on the Mac named in the README).
- With `idle = "hidden"` the closed island could go on being drawn 60 times a
  second; a tab was drawn as often for as long as a note stood in it.
- Covers are kept at the size they are shown in.

`make gates` catches more ways round the rules about files and programs. Code
nothing used is gone, and so are copies: the timers, the question with a button,
the test's held-back work. After this: `make test` 680 tests in 98 suites,
`make e2e` 64 in 7, 3,362 KB in files.

### Fixed: the song's title on the closed island

- "Show the song's title on the closed island" made the island wider and left the
  room empty, on every screen (found by hand on 2026-12-20). The title stands
  beside the cover now and the artist beside the bars; without a notch both stand
  together.

### Fixed: the Mac froze when Accessibility was switched off

- Switching Accessibility off for Condu while it ran left no click or key
  reaching any app until the Mac was restarted (found by hand on 2026-12-20,
  macOS 26.3.1). Condu answers the volume keys through an event tap, which
  stayed when the permission went, and macOS refused everything that came
  through it. The permission is now looked up every second while there is a tap,
  and without it the tap is torn down. For Caps Lock alone the tap only listens.
  Tried again by hand the same day: the keys went back to macOS, nothing froze.
- Accessibility given straight in System Settings is noticed within a few seconds;
  before, only when one got there by Condu's own button.
- Tests that set the clock back failed on a Mac started minutes before.
- After this: `make test` 605 tests in 94 suites, `make e2e` 58 in 7.

### Added: Settings say which permission is missing

- A setting that needs a permission from macOS (the volume keys, Caps Lock, the
  Mac's notifications, the screenshot key) says below it whether it is there,
  with a button while it isn't: "Allow…" while macOS can still ask, otherwise the
  page of System Settings. For Wi-Fi and Bluetooth it says what the permission
  adds. What is changed in System Settings shows within a few seconds.
- A new page, Permissions, lists them all, with what each is for. The buttons for
  Accessibility and Automation moved there from Data & about.
- Every text of the Settings window is in Turkish now, and a test sees to it: more
  than fifty were not.
- After this: `make test` 599 tests in 93 suites, `make e2e` 58 in 7.

### Fixed: the Wi-Fi and Bluetooth popups that never came

Found by hand on 2026-12-20.

- Without the Location permission macOS tells no network's name, and without a
  name there was no popup and no word why. Joining and leaving are now said
  without the permission too ("Wi-Fi", "Connected"), with it by the network's
  name. The Wi-Fi tile says "Connected" as well.
- A Bluetooth keyboard, mouse, headset or speaker coming or going is now said
  without the Bluetooth permission as well, without its name, from what macOS
  lists in public (the I/O Registry and Core Audio). Nothing brings up a question.
- "Allow…" in the Wi-Fi list did nothing: the app's signature did not say that
  it may ask for Location, and macOS then refuses in silence. It does now, and
  `make gates` compares the two. Once the question was answered with no, the
  button opens the page of System Settings instead, because macOS does not ask
  twice; after a yes the list fills at once.
- After a restart the Wi-Fi list asked again for a Location permission that had
  been given: macOS answers a moment after it is first asked, and Condu asked
  anew, and read too early, at every look.
- "Disconnect" in the Bluetooth list says "Working on it…" until the device is
  really gone; macOS says "done" at once and takes a second or two.
- A Bluetooth permission given again (after a rebuild) would not have reached
  the popups until a setting changed, the Space changed or the Mac woke. (Found
  while looking for the above, in a test.)
- After this: `make test` 594 tests in 92 suites, `make e2e` 57 in 7.

### Changed: the documents

- The same facts stood in up to nine documents, and some copies had gone stale.
  Each fact now has one home, named in a table in `CLAUDE.md`; the others link
  to it. `CLAUDE.md` is less than a quarter of its length; what matters in one area only
  moved to `.claude/rules/`, where it is read when that area is worked on.
- Nothing is pushed without the user's approval, asked for before each push.
- Commit messages follow Conventional Commits; how, is in
  [CONTRIBUTING.md](CONTRIBUTING.md#commit-messages).
- `make gates` also checks the documents (`scripts/check-docs.py`): links that
  lead nowhere, numbers of tests and sizes outside their home, and the length of
  `CLAUDE.md`.

### Fixed: "Condu was prevented from modifying apps on your Mac"

- macOS said so when an app was opened from Search (found by hand with Visual
  Studio Code; the AI tab used the same way). Condu never writes into an app: it
  asked macOS to open the app like any file, and for a file macOS wants to pass
  on the right to write to it as well. Apps are now opened as apps.
- After this: `make test` 591 tests in 92 suites.

### Fixed: macOS asked for a permission again and again

- After a new build macOS went on asking for Screen Recording though it was
  switched on (found by hand): the entry belonged to the build before, and
  switching it off and on doesn't renew it. `make signing` makes a certificate
  of one's own, once, and `make app` signs with it from then on, so macOS takes
  every build for the same app and the permissions stay. Without it the app is
  signed ad hoc as before.
- The Tools tab now says what to do when the permission is on and refused: take
  Condu out of the list with "−" and press Area again.
- Not helped by this: a followed calendar's key must still be unlocked after a
  build. The Keychain goes by an Apple team, which such a certificate lacks.

### Tried by hand

- Screenshots, on 2026-12-19: macOS' question for Screen Recording, giving the
  permission, the restart, an area picked with macOS' own picker, and a picture
  that shows the other apps. The permission outlived a rebuild signed with the
  same certificate.
- The volume keys and Caps Lock, on 2026-12-19: without Accessibility macOS
  answers the keys and the island shows the level too; with it only the island
  does, noticed without a restart. Sixteen presses from silence to full, the
  quarter step, mute, and the keys Condu leaves alone. On 2026-12-20: with the
  settings switched off the keys are macOS' again; the Accessibility permission
  outlived a rebuild; the popups for the charger, the microphone, Wi-Fi and
  Bluetooth, the last two with and without a permission; the questions for
  Location and Bluetooth and the two lists after them; the volume line, mute
  and the sound outputs, and an HDMI screen whose level can't be set, where the
  keys stay macOS'; every tile of Quick Controls, with switching Wi-Fi,
  connecting and disconnecting a headset, and dark mode with its question
  answered with no and then with yes.
- The volume over a fullscreen film, on 2026-12-20: the level shows for a moment
  and the island neither stays nor opens; Caps Lock shows nothing there; paused,
  the keys are macOS' with its own popup, and the island's again once shown.
- A second display, on 2026-12-20: the island on the main screen or on the one
  with the pointer, sharp on both, after pulling the cable and plugging it in
  again, and alone with the lid closed.
- Music, on 2026-12-20, with Apple's Music and Spotify: no question before
  "Allow…", its "no" and its "yes", the buttons, the seek line and the player's
  volume, lyrics, choosing between the two, and no player started by the tab.
- Notifications, on 2026-12-20, with the real Notification Centre of macOS
  26.3.1: nothing read and nothing asked before "Switch on"; with Full Disk
  Access the list, by app, and no old one announced as new; a new one shown once,
  and not from a muted app; × and "Clear all" leave the centre as it is; nothing
  of it in the data folder. Without the permission the tab says so and opens its
  page.
- Once more after the fixes, on 2026-12-20: macOS' question about dark mode, with
  the island and the volume keys going on while it waits; Music and Spotify open
  at once, each with its own cover, and all that was tried with them before.
- The lock and sleep, on 2026-12-20: a reminder that came while the Mac was locked
  shows once after unlocking; one that came during sleep, and a timer that ran
  out then, are said once on waking, with the timer's sound, and the closed island
  shows the right time at once.
- A display plugged in while Condu runs, on 2026-12-20: the island goes to it with
  the pointer, and stays away from it alone while an app is full screen there. A
  picture of either screen, an area, and leaving the picker with Escape.
- The rest of screenshots, on 2026-12-20: a window, ⌃⇧4 from another app and with
  the tab switched off, the copy and the sound on and off, another folder, the two
  small pictures opened and dragged out; and Screen Recording never asked for,
  refused, given, and taken back.
- The Task Manager and Screen time, on 2026-12-20: next to Activity Monitor,
  which counts differently (the README says how); an app with unsaved work asked
  to quit, then forced; time counted for the app in front, not while nobody
  touches the Mac, but on during a film; a day's apps, the bin, and the tab
  switched off.
- Search, the shelf and the clipboard, on 2026-12-20, with a real mouse and
  keyboard: ⌥Space from another app, a file found and shown in Finder, the row of
  apps; a file dragged onto the island and out again, copied and moved; a text, a
  link, a picture and a file dragged out of the clipboard's list.
- Calendars and the weather, on 2026-12-20: Google and Outlook by their links, an
  event that repeats and one in another time zone, the note ten minutes before,
  a link that is a web page or there already; a place that doesn't exist; and all
  that goes online with Wi-Fi off. The calendars read again on opening the tab, and
  the notes and their sound, were tried the same evening.
- Wallpapers, on 2026-12-20, on two screens: all sections, a picture put up and the
  user's own back, one that moves, one in Downloads without a question, the colours
  of the theme "Wallpaper" with that question answered with no, and a second Space,
  which keeps its own.
- Typing, on 2026-12-20: Turkish letters, emoji and the shortcuts for text. Also
  starting at login, a password that stays out of the clipboard's list, and macOS'
  settings for less motion, less transparency and more contrast.
- The converter, on 2026-12-21, with real files: a camera's HEIC, four photos
  into one PDF, a three-minute 1080p film (cancelled, then 720p and M4A), an MP3
  and a FLAC, a `.docx` and an old `.doc`, a 120-page PDF and one with a
  password. Files dropped from Finder and picked in macOS' window, a second
  result named "… 2", the originals byte for byte the same, a read-only folder,
  system folders refused, the LibreOffice chip opening the download page, a
  job that goes on while the island is closed, a quit in the middle and its
  folder swept a day later, and no child processes. Not tried: LibreOffice
  itself and a Mac that cannot write HEIC; macOS asked no folder question.
- The picture of the day, on 2026-12-22: a new one came by itself after the Mac
  woke, and the user's own, put back, stayed when Condu was started again.
- Room for the menu bar while music plays, on 2026-12-22, with Spotify: the
  title goes first, then the island steps back to the notch; the menu beside it
  opens, and the title comes back when there is room.
- Private copies and the Keychain's question, on 2026-12-22, with a made-up
  entry in Apple's Passwords: left out by default, kept sealed and shown as dots
  with `keep_private`, and pasted back. With a build macOS hadn't seen: no
  question at the start, "Deny" leaves the calendars locked, and "Always Allow"
  for the private copy opens them too, also after a restart.
- Without Accessibility and Full Disk Access, on 2026-12-22: the island covers
  the menus of a long app but still steps back to the notch when the menu bar's
  icons reach it, and comes back after. macOS did not ask before the converter
  put a result into Downloads.
- LibreOffice 26.8.4, on 2026-12-22, freshly downloaded and first started by
  Condu, which noticed it without a restart: a workbook into PDF and CSV, slides
  into PDF and JPG, a PDF into Word. The user's own open LibreOffice kept
  running. Cancel ended Condu's within two seconds, the limit at 120.
- Left open for 13 hours, on 2026-12-22 and 23, with the sound output switched
  six times and the Mac asleep for about 8.4 of them: memory went from 36 to
  44 MB with the switching and no further overnight (43 to 47 MB), the processor
  use when idle stayed the same, macOS wrote no report, and in the morning the
  island, its tabs and the volume popup answered at once.
- Reading Notification Centre, on 2026-12-23: opening the tab three times left
  the times and sizes of macOS' files as they were, looked at in Finder.
- The Tools tab in Turkish, on 2026-12-23, looked at in screenshots of the real
  screen: the popup, the last two pictures, a one-page PDF with its formats and
  the JPG made from it. No text was cut off.

### Added: your apps in Search

- While nothing is typed, the Search tab shows a row of up to seven apps the
  user picked, with a dot under those that run. A click opens one or brings it
  to the front; dragging one along the row moves it. They are picked in the tab
  itself ("Add", later "Edit") and kept in `apps.json`. `[search] apps = false`,
  or the switch in Settings, hides the row. The macOS Dock is neither read nor
  changed.
- Six new texts, in Turkish too; the other ten languages follow in Phase 6.
- The end-to-end tests' island no longer heeds the real mouse: a click of
  whoever used the Mac meanwhile closed it and failed a test now and then.
- After this: `make test` 590 tests in 92 suites, `make e2e` 56 in 7.

### Fixed: the microphone tile

- Condu stood still for about nine seconds after the Microphone tile was
  pressed, and clicks made meanwhile were then carried out one after the
  other, so the microphone seemed to switch itself on and off (found by hand).
  Since Phase 4 the ways Condu listens to Core Audio were never really taken
  away: Swift hands over a new copy of a block at every call, so Core Audio
  found nothing to remove and said it had worked. They doubled at every change
  of the sound device in use (headphones coming or going), and every change of
  the volume or the microphone was then handled thousands of times. They are
  now taken away for good, and news that comes in together is told once.
- After this: `make test` 578 tests in 90 suites.

### Fixed: building with newer Swift toolchains

- `make app` stopped with "build failed: .build/arm64-apple-macosx/release/Condu
  is missing" although `swift build` had finished: newer toolchains (the Swift
  Build backend) put the program in `.build/out/Products/Release`, and older
  ones using XCBuild for `--arch` in `.build/apple/Products/Release`.
  `scripts/build-app.sh` now asks SwiftPM where the program is.
- A build that failed was not noticed when an earlier one had left its program:
  `make app` packed the old one and said "built". It now stops.

### Changed: the licence files

- `LICENSE` now holds Condu's own licence (MIT) and nothing else. What comes
  from others is named in the new `THIRD-PARTY-NOTICES.md`, with its licences.
- Both files are now inside the app. Before, a built app carried the brand
  icons' licence but not that of the translations, which asks for it; an
  end-to-end test now looks for both.
- The README introduces Condu itself; where its design and its translations
  come from is in its Licence section.
- After this: `make e2e` 55 tests in 7 suites. (One of them, about a calendar's
  event, failed in the last quarter of an hour before midnight; the test was
  wrong, not the app, and is corrected.)

### Added: Phase 5, Tools

At the phase gate (2026-12-18): `make test` 577 tests in 89 suites,
`make shots` 213 tests in 43 suites and `make e2e` 54 tests in 7 suites
passed, none waiting for a permission (every path behind a permission is
driven with a scripted adapter). Eight tests are skipped unless asked for:
seven in `make test` (four that ask the real services, one that changes the
real desktop, one that moves the real volume and one that takes a tiny
screenshot) and one in `make e2e` where the built app asks the real services.
`CONDU_LIVE_SCREEN=1` was run by hand that day and passed (the real tool
wrote a 16 × 16 pixel PNG); the other seven were not run again: the volume
one last on 2026-12-17 (Phase 4), the rest in Phase 3. 3,243 KB in files
(3,320 KB on disk) of the 10,240 KB allowed; the executable is 2,438,208
bytes (2,102,624 at the Phase 4 gate); 33 files in the bundle; arm64 only,
macOS 11.0 and later, 50 public libraries (45 before; the five new ones are
Swift's layers for AVFoundation and PDFKit, which are part of macOS and not in
the bundle); the forbidden-API scan found nothing.

**The app can now start a program,** and only two, after a click or key of the
user: macOS' own `screencapture` for a screenshot, and LibreOffice's `soffice`,
if it is installed, to convert a spreadsheet or a presentation (or a PDF into
Word). `Sources/ConduKit/System/Run.swift` is the only place that starts one;
how, is in [SECURITY.md](SECURITY.md).

- **Tools** (new tab, no longer a placeholder): two tiles.
- **Screenshots.** **Area** opens macOS' own picker (drag an area, Space for a
  window, Esc to leave) and **Screen** takes the whole display the island is
  on. The screenshot key (`[screenshots] hotkey`, ⌃⇧4 at first) does the
  first from any app; it is registered only while the Tools tab is switched on.
  The island closes first and the tool starts 0.4 s later. Pictures are taken
  by macOS' own tool; Condu never reads the screen itself. They are saved as
  "Screenshot 2026-12-18 at 03.45.12.png" (a second one in the same second
  gets " 2") in `~/Pictures/Screenshots`; `[screenshots] folder` changes that
  (a full path or one that starts with `~/`; with `--data-dir` the default is
  `<data folder>/screenshots`, so a test's Condu never writes into the user's
  Pictures). `[screenshots] copy = true` (the default) puts each one on the
  clipboard too (not above 24 MB), and `[screenshots] sound = true` (the
  default) plays macOS' camera sound. A button opens the folder; the last two
  show as small pictures, which open on a click and can be dragged out. A
  popup says "Screenshot taken" with the file's name, or "No screenshot" and
  why; leaving the picker says nothing.
- Without macOS' **Screen Recording** permission no picture is taken, and the
  tile says how to allow it. macOS asks only after a click on a screenshot
  button or the key, never when the tab opens.
- **Convert files.** Files come in by a drop on the island while the Tools
  tab is in front (on any other tab a drop still goes to the File shelf) or by
  **Choose files** (macOS' own window). Files of one kind are converted
  together; chips offer the formats; a bar shows the progress and Cancel
  stops it; then "Saved as …", **Show it** (in Finder) and **More files**.
  The original is only read. The new file goes beside the original under a
  name nothing has yet ("report.pdf", "report 2.pdf"): nothing is overwritten.
  If that folder can't be written to (read only, or a place the gate
  refuses), the tile offers **Choose a folder…**. Several results from one
  file (the pages of a PDF or a document as pictures, a CSV for each sheet)
  go into a folder named after the original ("report/report 01.png"…).
- What can be made, all with macOS' own frameworks and nothing asked of the
  internet. Pictures (png, jpg, heic, tiff, bmp, gif, webp) into PNG, JPG,
  HEIC, PDF (several pictures become one PDF, a page each), TIFF, BMP. Sound
  (mp3, m4a, wav, flac, aac, aiff, caf) into M4A, WAV, FLAC. Video (mp4, mov,
  m4v, 3gp) into MP4, MP4 720p, M4A, WAV. Documents (docx, doc, rtf, odt,
  txt) into PDF, Word, Text, RTF, JPG, PNG. PDF into Text, JPG, PNG (and Word,
  only with LibreOffice). Spreadsheets (xlsx, xls, xlsm, ods, csv) into PDF,
  Excel, CSV, and presentations (pptx, ppt, pptm, ppsx, pps, odp) into PDF,
  PowerPoint, JPG, PNG, **only if LibreOffice is installed in
  `/Applications`**; without it the tile says "Needs LibreOffice (free)" and a
  chip opens libreoffice.org's download page in the user's browser (Condu
  itself still asks the internet nothing).
- Limits that are on purpose: **MP3 can't be written** (macOS has no MP3
  encoder; the chip is shown dimmed and can't be pressed). A Word file is
  read by AppKit's own reader: text, fonts, colours, lists and simple tables
  survive; pictures inside it, headers and footers, footnotes and the page
  layout do not. HTML and web archives are never read (their reader could
  load things from the internet). Sound comes out with at most two channels.
  A picture's own data (camera, place, date) is not carried over; its
  orientation is applied to the pixels. A film or sound file is opened so
  that media it names elsewhere is never fetched.
- **`FileGate`** learned to hand results over (`workFolder`, `deliver`): made in
  a folder of Condu's own, then moved under a free name in one step of the
  system's, so that nothing is ever overwritten.
- **`scripts/check-forbidden.sh`** has two new rules: low-level file calls
  outside `FileGate.swift`, and a framework that writes a file outside the
  converter.
- **Settings:** a new page "Tools" with the screenshot key (moved from
  Search; the key `[screenshots] hotkey` is the same), the folder, "Copy each
  screenshot" and "Play the camera sound".
- Four new adapters (`runner`, `screen`, `picker`, `converter`), each with a
  scripted twin, and tests at all three levels. The end-to-end tests convert
  made-up pictures for real and start no program.
- 15 new texts in Turkish (the block at the end of `Resources/lang/tr.txt`);
  the other ten languages get Condu's own texts in Phase 6, as before.
- New picture in `docs/pictures/`: `tools.png` (24 files there now), drawn by
  the drawing tests with made-up content: the Tools tab with two pictures
  ready and two screenshots. The pictures of the tab were looked at, usual and
  narrow width, in English and in Turkish.

### Added: Phase 4, System tabs

At the phase gate (2026-12-17): `make test` 395 tests in 63 suites,
`make shots` 109 tests in 25 suites and `make e2e` 46 tests in 6 suites
passed, none waiting for a permission; nine are skipped unless asked for
(the eight that touch the real services, desktop, volume and screen, and one
that only `make package` runs with a key). Seven tests are skipped unless asked
for: four that ask the real services, one that changes the real desktop and
one that moves the real volume in `make test`, and one in `make e2e` where
the built app asks the real services. The volume one was run by hand that day
and passed; the other six were last run earlier the same day, in Phase 3.
2,913 KB in files (2,992 KB on disk) of the 10,240 KB allowed; arm64 only,
macOS 11.0 and later, 43 public libraries; the forbidden-API scan found
nothing.

Everything of this phase that talks to macOS stands behind an adapter, and
in the tests each adapter is a scripted one. No permission is asked for on the
app's own initiative, and no process is started: AppleScript runs inside the
app.

- **Music** (new tab): what plays in Apple's Music or in Spotify, with the
  cover, title, artist, the player's name, a seek line with the time passed
  and the time left, previous, play or pause and next, and the player's own
  volume. While something plays the closed island shows the cover and three
  bars (on a screen without a notch also the title). Two public ways are
  used: the notice each player sends to every app when what plays changes
  (`com.apple.Music.playerInfo`, `com.spotify.client.PlaybackStateChanged`),
  which needs no permission, and AppleScript for the exact place in the song,
  the cover, the volume and the buttons, which needs macOS' Automation
  permission once per player. A player is asked only once the user has allowed
  it (see "Fixed"), and nothing is ever said to a player that is not running.
  Without the permission the tab shows what the notices say and has a button
  that opens System Settings; a button that cannot reach the player changes
  nothing on screen. `[music] player = "auto" | "music" | "spotify"`.
- **Synced lyrics have their place:** with `[music] lyrics = true` (off by
  default) the line being sung shows with the next one under it, from LRCLIB.
- Spotify's cover is fetched through `Net` from the address Spotify gives,
  only from its own picture hosts (`i.scdn.co`, `*.scdn.co`,
  `*.spotifycdn.com`), at most 3 MB. Music's cover comes from Music itself.
- **Quick Controls** (new tab): eight tiles. Wi-Fi opens the networks in
  range (each name once, the joined one first, "Secured" or "Open network",
  looked for every 8 seconds while the list is open) with the on/off switch
  in its header; Bluetooth opens the paired devices with Connect and
  Disconnect; Dark mode and Microphone are switches; Night Shift, Focus,
  Display and Battery (percent, "charging") open their page of System
  Settings, because macOS has no public way to switch them. A volume slider
  with mute and percent, and the sound outputs: a click makes one the output
  in use. Network names need the Location permission; without it the list
  says so and "Allow…" makes macOS ask. Bluetooth is not touched until its
  list is opened for the first time (`{"bluetooth": true}` in
  `controls.json`). Dark mode goes through System Events (Automation); if
  macOS says no, the tab says so. The Mac is read only while the tab is open.
- **Popups from the Mac** (`SystemPopups`): the volume and mute as a level,
  the microphone muted or on, the charger going in or out with the battery's
  percent, Caps Lock, a Wi-Fi network joined or left (`[popups] wifi`, off by
  default), a Bluetooth device connecting (and with `bluetooth_gone`
  disconnecting; only once the Bluetooth list was used). Each source is
  listened to only while its popup is switched on.
- **The volume keys:** with macOS' Accessibility permission and `[popups]
  take_volume_keys = true` (the default) Condu answers the volume and mute
  keys itself (a sixteenth per press, a quarter of that with ⇧⌥; louder takes
  mute away), so macOS' own popup does not show as well. Without the
  permission nothing is taken from macOS and the level still shows when it
  changes. The permission is only looked at, never asked for; Settings →
  Data & about has a button that opens the page. Caps Lock popups need the
  same permission. An output without a level of its own and the brightness
  keys are left to macOS.
- **Task Manager** (new tab): four graphs of the last 60 readings (CPU, RAM,
  DISK, NET) and the apps that use the most, an app with all its processes as
  one row, sorted by processor or memory (`[taskmgr] sort`, a click on the
  column's name), with a "Find an app" box. Measured once a second only while
  the tab is open, with Mach host statistics, libproc, I/O Kit's disk
  counters and the interfaces' byte counters; programs of other users are
  left out. There is no GPU tile: macOS documents no call for it.
- **Ending an app** from the Task Manager: only apps of the user's own that
  sit in the Dock, never Condu, Finder, the Dock, the login window or
  SystemUIServer, never a bare program. × asks "End / Cancel"; End asks the
  app to quit as its own Quit would (`NSRunningApplication.terminate()`); if
  it is still there after 3 seconds "Force end" is offered and needs one more
  click (`forceTerminate()`). No signals and no administrator rights.
- **Screen time** (new tab): how long each app was in front today, on a day
  or over the last 7 days (bars for the seven days), and how long it ran
  behind the others; at most 30 apps listed. Counted while the tab is
  switched on, with the island open or closed, from macOS' own notices (an
  app comes to the front, the Mac sleeps or wakes, the screen goes off) and
  a look every 15 seconds while the screen is on. A span over 40 seconds
  counts as sleep, and nobody is "there" after 2 minutes without keys or
  mouse unless something keeps the screen on. Kept for 14 days in
  `screentime.json`: names of apps, where each app is and milliseconds,
  written at most once a minute. The bin forgets everything, on the second
  click.
- **Notifications** (new tab): what Notification Centre holds, grouped by
  app, newest first, with a bell per app that mutes its popups
  (`[notifications] mute`), × to take one off the list and "Clear all" that
  asks once more. The centre's database is opened read-only and never
  changed; at most 200 records; read again when the file changes and when
  the tab is opened. Needs Full Disk Access, which only the user can give;
  without it, or when the file is not laid out as expected, the tab says so.
  New notifications pop up once (`[popups] notifications`), not those of
  muted apps and not what was already there; the closed island counts unread
  ones (up to 9). Condu's own reminders, event notes and ended timers are
  listed under "Condu". Nothing of a notification is written to disk or to
  the log.
- Adapters behind `host.services`: `music`, `audio`, `wifi`, `bluetooth`,
  `power`, `appearance`, `keys`, `processes`, `usage`, `notices`, each with a
  scripted twin for tests. Sources with several listeners give a token back
  from `watch`. `ScreenTime`, `TaskLogic`, `Notices`, `MusicLogic` and
  `ControlsLogic` in `ConduCore`.
- Tests: `SystemTabsTests` (unit, and drawing with scripted adapters),
  `SystemTabsE2E` and `MusicControlsE2E`. With `--e2e` every one of these
  adapters is scripted, and the `service` control command tells it what to
  answer. `CONDU_LIVE_AUDIO=1` runs the one test that moves the real volume
  by a quarter of a key's step and puts it back. On every `make test` the
  real Mac is read, read only: it is measured twice, the calls of Screen
  time answer, and the sound devices, battery, Wi-Fi power and light or dark
  are read; `MacNotices` is run against a database the test makes itself.
  `FakeHost` now keeps the config text it was started with when a tab sets
  one more key.
- 32 new texts in Turkish (the block at the end of `Resources/lang/tr.txt`).
- New pictures in `docs/pictures/`: `music.png`, `music-closed.png`,
  `controls.png`, `controls-wifi.png`, `taskmgr.png`, `screentime.png` and
  `notifications.png`.

### Changed

- **`[notifications] system` is now `false` by default** (it was `true`,
  while nothing read it). The Notifications tab offers "Show your Mac's
  notifications here?" with a "Switch on" button: reading the centre needs
  Full Disk Access, and nothing that leads to a permission starts by itself.
  A `config.toml` that says `system = true` keeps doing so.

### Fixed

- The three bars on the closed island moved for a second or two after the
  island closed and then stood still while the song went on (found by hand).
  They were only drawn while the island itself was moving. They are now layers
  with an animation that repeats, played by macOS, and go on for as long as the
  song does; Condu draws nothing for it. With macOS' "Reduce motion" they stand
  still. They go in fifteen small steps a second: moving them smoothly cost
  macOS' window server more than twice as much (docs/footprint.md, in Turkish).
- After this: `make test` 410 tests in 67 suites, `make shots` 124 in 29,
  `make e2e` 49 in 6, all passed; 2,959 KB in files.
- After "next" or "previous" (and when a song ended by itself) the Music tab
  and the closed island went on showing the song before, with its cover, until
  the tab was opened again (found by hand with Spotify). macOS holds back the
  notices other apps send from an app that was in front once and no longer is;
  opening Condu's Settings was enough. They are now taken at once, as are the
  two others Condu listens to (the accent colour, "open Settings" from a second
  start). And after "next" and "previous" the tab looks by itself, every half
  second for two seconds, so it does not depend on the notice; a player that
  is asked too early and still names the song before is asked again.
- After this: `make test` 407 tests in 66 suites, `make shots` 121 in 28,
  `make e2e` 48 in 6, all passed; 2,955 KB in files.
- macOS' question whether Condu may control Music or Spotify came up without
  the user having asked for anything (found by hand after Phase 4 closed). Two
  ways led there: the island opens on the tab used last, so resting the
  pointer on it "opened the Music tab"; and Condu remembered which players had
  been allowed, while macOS forgets that when the app is rebuilt, so the next
  song brought up the question with the island closed. Now the tab shows what
  the player's notices say, with an "Allow…" button, and macOS asks only when
  that or one of the player's buttons is pressed; a button is then carried out
  once the answer is yes. The question no longer holds up the island. Nothing
  about the players is remembered any more (`music.json` is gone, an old one
  is deleted).
- The Bluetooth question had the same fault: once the list had been used,
  macOS asked at the first start after every rebuild. Condu now leaves
  Bluetooth alone while macOS would have to ask, and the list waits for the
  answer, fills by itself, and says how to allow it after a no.
- After these: `make test` 405 tests in 66 suites, `make shots` 119 in 28,
  `make e2e` 48 in 6, all passed; 2,939 KB in files, 45 public libraries
  (CoreBluetooth is new: only its call that says where the permission stands).
  Six new texts, in Turkish; the other ten languages follow in Phase 6.
- After a rebuild macOS asked for the Keychain password as soon as Condu
  started, without a word about why, and called the key "Condu clipboard key"
  although a calendar wanted it (found by hand on the test Mac after Phase 4
  closed). macOS ties the key to the build that made it. Condu now reads the
  key without letting macOS ask; when it would have to, the Calendar tab has a
  badge and a card with an "Unlock…" button, and macOS asks only after that is
  pressed, after a calendar's link is pasted, or after a private copy is
  clicked. With private copies switched on the Clipboard tab says when they
  can't be kept. A new key is called "Condu key for calendar links and private
  copies"; one made earlier keeps its name. (The first version of this fix,
  `f9ac3ad`, renamed it, and that alone made macOS ask at the start and at
  every opening of the tab. The test had missed it because macOS guards only
  the Keychains in `~/Library/Keychains` that closely; the test's own one now
  lies in such a folder.) Calendars that wait show in the list with
  a lock and can be removed there.
- Along with that: a pasted calendar whose link could not be sealed was
  followed until the next start and then gone. It is now refused, and the tab
  says why.
- After these two: `make test` 403 tests in 66 suites, `make shots` 117 in 28,
  `make e2e` 47 in 6, all passed; 2,933 KB in files. The nine new texts are in
  Turkish; the other ten languages follow in Phase 6.
- The Wallpapers tab said "macOS didn't take the picture" although the
  desktop had changed (found by hand on the test Mac, the day Phase 3 closed).
  macOS answers "done" at once when a picture is put up and goes on reporting
  the old one for a moment: about 0.13 s where it was measured. The tab read
  the desktop back immediately. It now waits until the desktop reports the
  new picture, looking every 0.05 s for at most 5 seconds (`WallDesk.settled`),
  for a picture going up and for the user's own coming back alike, and only
  then moves the ring, tidies old pictures and takes the island's colours.
  The remembered desktop of the tests can now report late too
  (`MemoryDesktop.lag`), which is how the tests would have caught it.
- With that fix the one test that changes the real desktop
  (`CONDU_LIVE_DESKTOP=1`) was run once and passed: the desktop reported the
  new picture at the second look, and the picture before it came back. The
  desktop showed an ordinary picture file at the time; "Yours" with a dynamic
  or aerial wallpaper is still untried.

### Added: Phase 3, Network

At the phase gate (2026-12-17): `make test` 324 tests in 51 suites and
`make e2e` 39 tests in 4 suites passed, none waiting for a permission; nine are skipped unless asked for
(the eight that touch the real services, desktop, volume and screen, and one
that only `make package` runs with a key). Six
tests are skipped unless asked for: four that ask the real services and one
that changes the real desktop in `make test`, and one in `make e2e` where the
built app asks the real services. The five that ask the real services were
run once by hand that day and passed; the one that changes the real desktop
was not run. 2,446 KB in files (2,524 KB on disk) of the 10,240 KB allowed;
arm64 only, macOS 11.0 and later, 39 public libraries; the forbidden-API scan
found nothing.

The app contains network code from here on. Nothing is asked of the internet
until the user pastes a calendar's link, types a place for the weather, or
opens the Wallpapers tab (or switches "a new wallpaper every day" on).

- **Calendars followed by their link**, in the Calendar tab: the list "Your
  calendars" (the calendar button beside the day's title, or Settings →
  Calendar → Your calendars → Manage…) with the steps for Google, Outlook and
  Todoist, a button that opens the service's settings page in the browser and
  "Paste link". `https://` and `webcal://` links of at most 2048 characters
  are taken; a link is checked in the background first and the tab says in
  words what it came to. At most 8 calendars, read only. Events from 62 days
  back to 400 days ahead are kept in memory and read again every 30 minutes
  and at the start; a calendar that stops answering keeps the events it had.
  A file over 10 MB is refused; at most 20,000 events a file and 1,000 times
  of one repeating event. The link is sealed (AES-GCM) and kept with the
  calendar's name and colour in `calendars.json`; it never goes into the log.
- Events show on their day in their calendar's colour, all-day ones first,
  mixed with reminders by time; up to three dots under a day in the month.
  Ten minutes before an event that is not all-day the island says so, once
  (`[calendar] event_reminders`, on by default).
- **Reading calendar files:** iCalendar with repeating events (RRULE: daily,
  weekly, monthly, yearly; INTERVAL, COUNT, UNTIL, WKST, BYDAY, BYMONTHDAY,
  BYYEARDAY, BYMONTH, BYSETPOS), EXDATE, moved occurrences (RECURRENCE-ID)
  and cancelled events. A rule that repeats more often than daily, or one
  that cannot be followed, shows the event once. Time zones come from macOS;
  the Windows names Outlook writes are turned into the usual ones by a table
  of 140 names. The repeat rules were checked against 16 of RFC 5545's own
  examples, the source project's cases, and 4,000 made-up rules compared with
  a second, slow calculation that asks the Mac's own calendar day by day.
- **Wallpapers** (new tab): nine sections as chips. Calm, Anime, Ghibli,
  Nature, Space, City and Minimal come from Wallhaven (only pictures marked
  safe for work, at least as large as the screen), Today from Bing's picture
  of the day and the days before it, Photos from Unsplash through Picsum. A
  click fetches the picture, cuts it from its middle to the largest screen's
  size in pixels, saves it as a JPEG under `wallpapers/` and puts it on every
  screen through `NSWorkspace`. Of several clicks made meanwhile the last one
  counts. Of the user's own wallpaper only the place of its file and how it
  was fitted are remembered (`wallpapers/kept.json`); the card "Yours" puts
  it back. Of the pictures Condu put up the 12 newest stay, and whatever a
  screen shows is never deleted. A full picture over 40 MB or a card over
  4 MB is refused, and so is anything that is not a JPEG or PNG.
- **A new wallpaper every day:** the round-arrow button in the tab, or
  Settings → Widgets (`[wallpapers] daily`, `section`). The day's first
  picture of that section goes up once a day, also with the island closed;
  the same picture is never put up twice.
- **Weather** tile in the Widgets tab, from Open-Meteo, once a place is typed
  (`[widgets] place`): the temperature now, the sky in words, "feels like",
  today's low and high and the next three days, with small drawn pictures of
  the sky. Asked when the tab is opened, at most every 30 minutes; after a
  failure again after 20 seconds. A click on the temperature switches °C and
  °F (`[widgets] unit`: `auto`, `celsius`, `fahrenheit`). `latitude` and
  `longitude` skip the lookup of the name. "No place by that name" and "The
  weather service didn't answer" are told apart. The Widgets tab now has
  three tiles; a narrow timer tile shows signs instead of words on its
  buttons.
- **`theme = "wallpaper"`** takes its colours from the desktop's picture: the
  hue there is most of gives a dark tint and a readable accent. The picture
  is looked at when Condu starts, when Condu changes it, when the Space
  changes and when the Mac wakes.
- **Synced lyrics, without a place to show them yet:** reading timed lines and
  asking LRCLIB (`Lyrics`, `LyricsSource`; only with `[music] lyrics = true`,
  off by default). Nothing calls this until the Music tab of Phase 4.
- `Net`: the one way the app goes online. A `URLSession` with no cookies, no
  cache on disk and no stored credentials; https only, redirects only to
  https; never a name or password; `User-Agent: Condu/0.1.0`; an answer
  larger than the caller's limit is refused; 20 seconds of patience; never on
  the main thread; the address is never logged. The rules are `NetRules` in
  `ConduCore`.
- `Work`: where slow work is done and how its result comes back; tests make
  it run on the spot. `Desktop` (`MacDesktop`, and `MemoryDesktop` for tests)
  and `PictureTools` (cutting a picture to a size, small cards, a picture's
  colours). `Painter.polygon`.
- Tests: `FeedsTests` and `NetLogicTests` (unit), `NetTabsTests` and
  `LiveTests` (drawing and adapters), `NetE2E` with `StubServer`, a small web
  server on 127.0.0.1 that stands in for the internet. With `--e2e` the app
  asks only that stub (`CONDU_NET`) or nothing at all, and its desktop is
  only remembered. `FakeHost` gives every drawing test no internet, a
  remembered desktop and slow work done on the spot. `CONDU_LIVE_NET=1` and
  `CONDU_LIVE_DESKTOP=1` run the tests against the real things.
- Six new texts in Turkish (the block at the end of `Resources/lang/tr.txt`).
- New pictures in `docs/pictures/`: `calendars.png` and `wallpapers.png`;
  `calendar.png` and `widgets.png` drawn anew.

### Changed

- The Settings button "Your calendars, Manage…", which did nothing before,
  opens the list in the Calendar tab.
- A narrow drives tile in the Widgets tab says only "… free".

### Added: Phase 2, Local tabs

At the phase gate: 194 unit and drawing tests and 30 end-to-end tests passed,
none skipped; 2,049 KB in files (2,128 KB on disk) of the 10,240 KB allowed;
arm64 only, macOS 11.0 and later; the forbidden-API scan found nothing.

- **Notes:** a list on the left, the open note on the right; what is typed is
  saved by itself (`notes.json`). An empty note is not kept; at most 100
  notes.
- **Todo:** a task line and a list. A day or a time in the words ("pay rent
  friday") becomes the task's date; an overdue task shows in red; finished
  ones fold under "3 done" and can be deleted together (`todos.json`, at most
  300 tasks).
- **Calendar and reminders:** a month view, the selected day, and a line that
  reads English sentences such as "call mum 6pm" (the rules were carried over
  from the source project as they are). When a reminder's time comes, the
  island says it once, open or closed; one that was missed while the app was
  not running is said the next time it starts. Those that were said stay in
  the calendar for another week (`reminders.json`, at most 200).
- **Search:** apps (by the name macOS shows in the user's language and by
  their file's name), pages of System Settings, files by name from the Mac's
  own index (the home folder without its Library; `[search] files = false`
  switches that off) and sums ("12*7+3"; Return copies the answer). With
  nothing typed, the last 10 things opened from it (`search.json`). Return
  opens, ⌘Return shows a file in Finder. "Search the web for …" opens the
  browser, only when picked.
- **⌥Space** opens Search from any app, with the keyboard in its field. It is
  registered with macOS' hot key service and needs no permission; `[search]
  hotkey` changes it, and an empty value switches it off. If macOS refuses
  the combination, the island says so once.
- **AI:** 14 assistants as tiles that open their site in the browser, with
  their logos; `[ai] show` picks which, `[[ai.apps]]` adds the user's own apps
  and sites; at most 21 tiles.
- **File shelf:** files dragged onto the island wait in the tab until they are
  dragged out again, as a copy or a move; a click shows a file in Finder. Only
  the paths are kept (`shelf.json`, at most 60).
- **Clipboard:** a history of copied text, links, pictures and files, to copy
  back, pin, search or drag out (`clipboard.json`, pictures in `clipboard/`).
  On by default (`[clipboard] enabled`); at most `max_items` (200) entries and
  `max_images_mb` (200) of pictures. What was on the clipboard before Condu
  started is not taken. What a password manager marks as private is not kept;
  with `keep_private = true` it is kept sealed (AES-GCM, the key in the login
  Keychain), shown as dots and never searched.
- **Widgets:** the mounted drives with how full they are (a click opens one in
  Finder; an eject button for those that can be ejected) and a timer from 1 to
  1440 minutes with presets of 5, 15, 25 and 45. The timer goes on while the
  island is closed, which shows the time left; it survives a restart
  (`timer.json`) and ends with the system sound "Glass" and a pop-up.
- A small SVG reader of our own for the logos in `Resources/brands`, because
  macOS 11 and 12 cannot read SVG.
- Files dragged over the island open the tab that takes them; a tab can name
  the field that gets the keyboard when it is opened.
- Shared helpers: `DateText` (day and month names by language), `Debounce`,
  `WallClock` (minutes of local time).
- `FileGate.writePrivate`: a file only the user may read (0600).
- Unit, drawing and end-to-end tests for all eight tabs. The end-to-end tests
  watch a clipboard of their own (`CONDU_PASTEBOARD`), never the user's.
- `make pictures` (`scripts/pictures.sh`): copies chosen drawing-test pictures
  into `docs/pictures/`; the README shows them.
- Turkish translations of the texts that are new in Condu (the block at the end
  of `Resources/lang/tr.txt`), and a drawing test that draws every built tab
  in Turkish at both widths.
- The island says so once when macOS refuses the Search key.
- The first set of documents.

### Fixed

Found by the tests while Phase 2 was written:

- SVG attributes with a digit in their name (`x1`, `x2`) were not read, so
  gradients in the logos came out flat.
- On a Mac whose language is not English, an app was found in Search only by
  its translated name, not by its file's name.
- Opening the Clipboard tab while the history was switched off still took the
  last copy.
- The Clipboard tab's chips did not fit the narrowest island in languages with
  longer words, and the last ones were left out. They now give up padding
  first, and "Pinned" is a pin.

### Added: Phase 0, Foundation

- The SwiftPM skeleton: `ConduCore` (pure logic), `ConduKit` (AppKit), `Condu`
  (`main.swift`) and three test targets. Deployment target macOS 11.0, arm64
  only, no third-party dependencies.
- The `Makefile` and scripts: `build-app.sh` (release build, ad hoc
  signature), `test.sh` (Swift Testing with the Command Line Tools), `e2e.sh`,
  `check-size.sh` (the 10 MB limit), `check-compat.sh` (`minos 11.0`, arm64,
  only macOS's own libraries), `check-forbidden.sh` (the scan for forbidden
  APIs and paths).
- `FileGate`: the only gate all of the app's file writes go through. It
  refuses every path outside the data folder, its own temporary folder and a
  place the user picked; system folders are refused even when picked.
- `Kept`: JSON files written atomically in the data folder; a file that cannot
  be read is set aside with a `.bad` extension.
- `config.toml`: a small TOML reader, all the setting types and their
  defaults, a report of unknown keys and wrong values, and single-key editing
  that keeps the comments (those after a value too) and the order
  (`ConfigEdit`).
- i18n: `tr` / `trf`, tab-separated language files, 11 translation files (from
  the source project, MIT) and a choice by the Mac's language.
- The app icon (drawn anew for Condu) and `scripts/make-icon.swift`, which
  makes it.

### Added: Phase 1, Island shell

- Placement measured from the screen: on a screen with a notch the island is
  the notch made wider, with content in the two "ears", and opens downwards;
  on a screen without one it is a pill at the top centre, as tall as the menu
  bar. There is no table of models.
- The island window: a borderless panel that does not activate, above the menu
  bar, on all Spaces; glass (blurred) or a plain background.
- Spring-based size animation; a timer that runs only while something moves.
- Visibility rules: hiding in a full-screen app, pausing, four idle looks
  (clock, thin line, empty pill, hidden), the pointer's dwell time.
- Several screens: the screen the pointer is on, the main screen, or a fixed
  screen.
- The `Painter` drawing toolkit, hit regions, a scrolling list, real text
  fields, the drag-and-drop groundwork (taking files and dragging them out).
- A tab row with 15 tabs; the open tab is remembered across restarts. For the
  tabs, the `Panel` base class, `PanelHost`, `Services` and the registration
  point; a placeholder for a tab whose content is not written.
- Themes: automatic (black on a notch, glass elsewhere), 11 built-in sets, the
  user's own sets, opacity, the Mac's accent colour.
- The pop-up queue and its drawing (level, single word, two-line message).
- The skeleton of the Settings window: 11 pages, every change straight into
  `config.toml`.
- Live watching of `config.toml`: the island follows as soon as the file is
  edited.
- The menu bar icon (Settings, Pause, Restart, Quit); a single-instance check;
  opening the app again brings up Settings.
- The start-at-login adapter (`SMAppService`, a user LaunchAgent on macOS
  11–12); off by default, not tested yet.
- Command line: `--data-dir`, `--settings`, `--version`, `--help`, `--e2e`.
- The end-to-end test groundwork: a control socket that opens only with
  `--e2e <socket>` and takes one JSON command per line, and 15 shell
  scenarios.
- Off-screen drawing tests and `make shots`.

### Known gaps

What does not work yet and what has not been tried for real is in the README
under [Status](README.md#status); what comes next in
[docs/ROADMAP.md](docs/ROADMAP.md).
