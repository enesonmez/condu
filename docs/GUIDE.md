# Condu's guide

What Condu does, tab by tab and setting by setting. How to get it is in the
[README](../README.md); what works and what nobody has tried yet is in
[Status](STATUS.md).

[Install](#install) · [The island](#the-island) · [The tabs](#the-tabs) ·
[Settings](#settings) · [Keys](#keys) · [Permissions](#permissions) ·
[What goes online](#what-goes-online) · [Your data](#your-data) ·
[Performance](#performance) · [Questions](#questions) ·
[Not coming](#not-coming)

## Install

1. Download the `.dmg` from the
   [latest release](https://github.com/enesonmez/condu/releases/latest).
2. Open it and drag Condu to Applications.
3. Start Condu from there. macOS asks once whether you want to open an app from
   the internet.

Condu needs a Mac with Apple silicon and macOS 12 (Monterey) or later. It does
not run on Intel Macs. You can also [build it yourself](../README.md#build-it-yourself): it
takes one command and no Xcode.

### A copy you downloaded

The releases here are signed with an Apple Developer ID and checked by Apple. A
package that somebody made with `make package` and without such a certificate is
refused at the first start if it came from the internet. If you trust where it
came from: try to open it once, then press **Open Anyway** under System Settings,
Privacy & Security. On older versions of macOS, right-click the app and choose
**Open**. An app you built yourself opens without that question.

### Updates

Condu can install a newer version of itself, from this project's
[releases](https://github.com/enesonmez/condu/releases) on GitHub:

- **Settings, General, Look for updates** (off at first) looks a minute after each
  start and once a day; **Look now** looks at once. Either only tells you, by itself once for
  each version: rest the pointer on that popup, or click it, and the island shows what
  the new version brings, in your language. **Settings, General** shows the same.
  (From the update after 0.4.0 on: an older Condu doesn't know these lines.)
- **Install and restart**, in either place, fetches the update, checks that it is signed by Condu's
  makers and whole, puts it in the old one's place and starts it. If a check
  fails, nothing is changed. What is checked is in
  [SECURITY.md](../SECURITY.md#updates).
- After an update the island says once that it is installed. A click shows what is
  new; **Settings, About Condu** keeps it.
- Condu has to lie where you may write, such as Applications if you are the
  Mac's administrator.

### The first start

The island says "Condu is here". Bring the pointer there and it opens, as it will from then on, and
asks which tabs you want. All fifteen are on; click the ones to switch off, then **OK**. It waits for
your answer: until **OK**, or a click on a tab's sign at the top, it comes again whenever the island opens, and what
you switched off stays off. **Settings, Tabs** brings a tab back.

<img src="pictures/first-start.png" width="640" alt="The open island at the first start: “Which tabs do you want?”, all fifteen tabs with a tick, and OK">

## The island

Point at the island to open it; move away and it closes. Click the capsule icon
in the menu bar for **Settings…**, **Pause the island** (it stays away until you
choose **Show the island again**), **Restart Condu** and **Quit Condu**.

- **Placed by measuring the screen.** With a notch: the closed island is the
  notch made wider, what it shows sits in the two "ears" beside the notch, and
  it opens downwards, with the tabs on both sides of the notch. Without one: a pill in the middle of the top edge, as
  tall as the menu bar. No table of Mac models is involved, so a new model
  needs no update.
- **Opening and closing.** Rest the pointer on it (250 ms by default) or click
  it; it closes shortly after the pointer leaves, or at once when you click
  somewhere else. It stays open while you type in one of its fields.
- **Tabs.** All of them stand in one row, one click each; rest the pointer on one
  and its name shows. An orange dot means there is something new.
  **Settings, Tabs** switches each one on or off. To reorder them,
  change the `panels` list in `config.toml`. Scrolling over the tab row moves
  from one tab to the next. The tab you had open is remembered over a restart.
- **Names.** Rest the pointer on a tab for its name (and the key that opens Search). A button that
  is only a sign says its name after half a second, where the sign doesn't explain itself.
- **The edge.** The island's lower edge shows how far something is that goes on by
  itself: the song and the timer, open and closed, and the last hour before an event. In the
  Music tab drag along it to move in the song.
- **In the last hour before an event or a reminder** the closed island counts down to it: the
  minutes, and the edge. With "the song's title on the closed island" on, its name stands there too. A
  song or a timer comes first. If you chose a thin line or nothing for when nothing is going
  on, it stays that.
- **When nothing is going on**, the closed island can show a clock, a thin
  line, an empty pill, or nothing at all until you point at it (**Hidden**). On
  a notch the thin line is the notch itself.
- **It leaves the menu bar free.** When the menus of the app in front or the
  menu bar's icons reach under the closed island, it steps back to the notch
  (without a notch, to the thin line) and comes back when there is room. With
  music it first drops the title; the edge stays below the notch. The menus are seen only with macOS'
  Accessibility permission; without it only the icons are, up to macOS 26.
- **On macOS 27 the icons need the permission too.** Without it the closed island
  rests as the thin line and shows the clock once you [give it](#permissions). If
  you choose **Clock** for **When nothing is going on** in **Settings, Island**, it
  shows all the same, but may lie over the leftmost icons, macOS' own indicators
  among them, as the island does while music or a timer runs.
- **Shape.** Hanging from the edge or floating below the menu bar.
- **Several screens.** On the screen the pointer is on, the main one, or a
  fixed one.
- **Fullscreen.** The island hides while an app has the screen to itself, and
  ⌥Space does not open it there. Only the level shows for a moment when Condu
  answers a volume key (below). Hiding can be switched off in **Settings,
  Island**.
- **Popups.** The island shows a level, a word or a two-line message for a
  moment, one at a time, and keeps the ones that must be seen until it is
  free. Condu's own: a reminder, an event that is near or starts, a timer
  that ended, "Copied", or what became of a screenshot, a conversion or an
  update. From your Mac: the volume and mute as a level; the
  microphone muted or on, the charger going in or out (with the battery's
  percent) and Caps Lock as one word; a Bluetooth device connecting, a Wi-Fi
  network joined or left and a new notification as two lines (a click, or
  the pointer resting on it, opens the tab). **Settings, Popups** switches each one; a Wi-Fi network and a
  Bluetooth device going away are off at first. Wi-Fi and
  Bluetooth are said without any permission, only without a name; with
  Location and Bluetooth allowed, the network's or the device's name is there.
  Caps Lock needs macOS' Accessibility permission, and notifications show only
  once you switched them on in their tab; see [Permissions](#permissions). The brightness keys
  are left to macOS.

  <img src="pictures/popup.png" width="404" alt="A reminder shown by the closed island">

- **The volume keys.** Without a permission the island shows the level
  whenever it changes, next to macOS' own popup. If you add Condu under
  System Settings, Privacy & Security, Accessibility, Condu answers the
  volume and mute keys itself (a sixteenth per press as a Mac does, a quarter
  of that with ⇧⌥; louder takes mute away), and macOS' own popup no longer
  shows as well. While the island is paused the keys are macOS' again.
  `take_volume_keys = false` under `[popups]` leaves them to macOS always.

- **A menu bar icon.** It can be switched off; opening Condu again then brings
  up Settings.
- **12 languages**, following the Mac or picked in Settings: English, Deutsch,
  Español, Français, हिन्दी, 日本語, 한국어, Português (Brasil), Русский, Türkçe,
  Tiếng Việt and 简体中文.

**Colours**: **Settings, Island** has the sets (Petrol, Wallpaper, Glass,
Mono, Black, Graphite, Light, Ocean, Forest, Sunset, Rose, Violet), **Opacity**
(20 to 100 %) and **Use the Mac's accent colour**. Petrol, with lime, is Condu's own and what you get
until you pick another. **Wallpaper** looks at your desktop's picture: the
hue there is most of becomes a dark tint and an accent light enough to read.
macOS does not tell an app when you change the picture, so Condu looks when it
starts, when it changes the picture itself, when you switch Spaces and when
the Mac wakes; a change made elsewhere shows at the next of those moments.
With this set macOS may ask whether Condu may read the folder your picture is
in.

Each set as it comes (Petrol first; Wallpaper with the colours of the landscape behind it):

| | | |
|---|---|---|
| <img src="pictures/notes.png" width="280" alt="The Notes tab in the Petrol colours"><br>Petrol | <img src="pictures/theme-wallpaper.png" width="280" alt="The Notes tab in the Wallpaper colours"><br>Wallpaper | <img src="pictures/theme-glass.png" width="280" alt="The Notes tab in the Glass colours"><br>Glass |
| <img src="pictures/theme-mono.png" width="280" alt="The Notes tab in the Mono colours"><br>Mono | <img src="pictures/theme-black.png" width="280" alt="The Notes tab in the Black colours"><br>Black | <img src="pictures/theme-graphite.png" width="280" alt="The Notes tab in the Graphite colours"><br>Graphite |
| <img src="pictures/theme-light.png" width="280" alt="The Notes tab in the Light colours"><br>Light | <img src="pictures/theme-ocean.png" width="280" alt="The Notes tab in the Ocean colours"><br>Ocean | <img src="pictures/theme-forest.png" width="280" alt="The Notes tab in the Forest colours"><br>Forest |
| <img src="pictures/theme-sunset.png" width="280" alt="The Notes tab in the Sunset colours"><br>Sunset | <img src="pictures/theme-rose.png" width="280" alt="The Notes tab in the Rose colours"><br>Rose | <img src="pictures/theme-violet.png" width="280" alt="The Notes tab in the Violet colours"><br>Violet |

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

These work today. The pictures are drawn by the app's own drawing
tests with made-up content (`make pictures`): no song, network, app or
notification in them is anybody's. They show Petrol, Condu's own
colours, on a landscape the tests draw themselves; the photographs are in the public domain
([where they come from](../THIRD-PARTY-NOTICES.md#photographs-in-the-readme-and-the-guide)). For what each tab has and has not been
tried against, see [Status](STATUS.md).

<table>
<tr><td width="56%"><img src="pictures/music.png" width="628" alt="The Music tab: a song's cover, title and artist, the buttons, the player's volume, a seek line and two lines of lyrics"></td><td>

**Music.** What plays in Apple's Music or in Spotify: the cover, title and
artist, which player, the time passed and the time left, previous, play or pause
and next, and the player's own volume. The island's edge is the seek line. With `lyrics =
true` under `[music]` (off at first) the line being sung shows with the next
one under it, from [LRCLIB](https://lrclib.net). The title and artist come
from the notice each player sends to every app, which needs no permission; the
cover, the exact place in the song and the buttons are asked of the player
itself, and for that macOS asks you once per player (Automation), when you
press **Allow…** or one of the buttons. Say no and the tab still shows the
song (one that plays already when Condu starts, only once it changes) and says how
to allow the rest. A player is started from here only when nothing plays and you
press **Open Music** or **Open Spotify**.
`player` under `[music]` picks Music or Spotify when both have something; at
first the one that plays is shown.

</td></tr>
<tr><td width="56%"><img src="pictures/music-closed.png" width="480" alt="The closed island while a song plays: the cover and the title at the left of the notch, the artist and three bars at the right"></td><td>

**While something plays, the closed island shows it:** the cover at the left
of the notch and three moving bars at the right; on a screen without a notch
both in the pill. The bars move for as long as the song plays, and stand still
if you switched on macOS' "Reduce motion". At first the closed island keeps
its usual small size. `music_title = true` under `[island]` ("Show the song's
title on the closed island" in Settings) makes it wider while music plays and
adds the title and the artist, which is what this picture shows; `music_line =
true` keeps it a thin line instead. The line along its lower edge is how far the
song is; on a notch it lies just below it.

</td></tr>
<tr><td width="56%"><img src="pictures/notes.png" width="628" alt="The Notes tab"></td><td>

**Notes.** The notes at the left (from the second one on), the open one at the right. Whatever you
write is saved by itself; the first line is the note's title and stands larger. The bin asks
once more before it deletes a note. At most 100 notes.

</td></tr>
<tr><td width="56%"><img src="pictures/todo.png" width="628" alt="The Todo tab: how many tasks are due today, and the list"></td><td>

**Todo.** At the left how many tasks are still due today (with none due, how many
there are), and how many are late. Write a task and press Return. A day or time in the
words ("pay rent friday") becomes its date; overdue ones turn orange, done ones fold away
under "3 done". Rest the pointer on a task for the × that takes it away.

</td></tr>
<tr><td width="56%"><img src="pictures/calendar.png" width="628" alt="The Calendar tab: the next event large at the left, the day beside it, then the month"></td><td>

**Calendar.** At the left what comes next: when it is, and in the last hour how many
minutes are left, which the island's edge counts down too. Beside it the picked day, then
the month; **Today** leads back from another day. Write "call mum 6pm", "dentist
tomorrow 9:30" or "tea in 5 min" and the island says so with a short sound
when the time comes; while it is open it waits until you close it. One that
was due while Condu was off is said at the next start. The events of the
calendars you follow show on their day in their calendar's colour, all-day
ones first, mixed with your reminders by time; the island says so with a short
sound ten minutes before one begins and when it starts (**Settings, Tabs, Calendar**
switches each of the two, a third note five minutes before, and the sound).
Under a day there are up to three dots: one for a reminder, then one for each
calendar. The arrow keys walk through the days ([Keys](#keys)).

</td></tr>
<tr><td width="56%"><img src="pictures/calendars.png" width="628" alt="The list “Your calendars” in the Calendar tab"></td><td>

**Your calendars.** The small calendar button over the month, **Follow a calendar** on
a free day while none is followed (or
**Settings, Tabs, Calendar, Your calendars, Manage…**) opens this list. Pick Google,
Outlook or Todoist for three steps to its secret link and a button that opens
its settings page in your browser; copy the link and press **Paste link**.
Condu checks it first and says in words what it found. Up to 8 calendars, read
only: Condu never writes to one. They are read again every 30 minutes, and
when you open the tab after a while; one that stops answering keeps the events
it had. Repeating events, moved and cancelled ones and time zones are
followed. The link is a secret and is kept sealed; see [Your
data](#your-data).

</td></tr>
<tr><td width="56%"><img src="pictures/search.png" width="628" alt="The Search tab with results for “no”"></td><td>

**Search** (⌥Space). Apps, pages of System Settings and files by name. Return
opens, ⌘Return shows a file in Finder, the arrows move. With nothing typed: a
row of up to seven apps of your choice and the last 10 things you opened from
here. Files come from the Mac's own index (Spotlight's), by name only, from
your home folder without its Library; `files = false` under `[search]`
switches that off. "Search the web for …" is always the last row and opens
your browser; when nothing on this Mac goes by that name, it is the one button there is.

</td></tr>
<tr><td width="56%"><img src="pictures/search-apps.png" width="628" alt="The Search tab with nothing typed: a row of seven apps, dots under those that run, and the things opened lately"></td><td>

**Your apps in Search.** Press **Add** (later **Edit**), tick the apps you use
most, then **Done**. They wait there while nothing is typed: a click
opens an app or brings it to the front, a dot says it was running when the tab
opened, and dragging one along the row moves it. ⌥Space and a click, and you
are there. `apps = false` under `[search]` hides the row. It has nothing to do
with the macOS Dock, which is neither read nor changed.

</td></tr>
<tr><td width="56%"><img src="pictures/search-sum.png" width="628" alt="The Search tab answering a sum"></td><td>

**Sums in Search.** Type `12*7+3` or `200*15%` and the answer stands there
large; Return copies it, and the island closes and says "Copied".

</td></tr>
<tr><td width="56%"><img src="pictures/ai.png" width="628" alt="The AI tab"></td><td>

**AI.** Fourteen assistants (ChatGPT, Claude, Gemini, Perplexity, Copilot and
others) one click away: a tile opens the site in your browser and nothing
else. Choose which ones to show in **Settings, Tabs, AI**, and add your own apps or
sites with `[[ai.apps]]`; there is room for 21 tiles.

</td></tr>
<tr><td width="56%"><img src="pictures/shelf.png" width="628" alt="The File shelf tab"></td><td>

**File shelf.** Drag files onto the island and they wait here until you drag
them out again, into a folder or another app, as a copy or a move. A click
shows the file in Finder; rest the pointer on one for its folder and the × that takes it off. Only where the files are is kept; the files stay
where they were. At most 60.

</td></tr>
<tr><td width="56%"><img src="pictures/clipboard.png" width="628" alt="The Clipboard tab: what was copied as cards side by side"></td><td>

**Clipboard.** The text, links, pictures and files you copied while Condu ran, as cards
side by side, the newest first; the wheel or two fingers go through them. Click one to copy it
again, or drag it out; its pin and its × show under the pointer. The search marks what it found.
The bin asks once more, then clears all but what is pinned. What a password
manager marks as private is not kept at all. On by default; **Settings, Tabs,
Clipboard** switches it off. More under [Your data](#your-data).

</td></tr>
<tr><td width="56%"><img src="pictures/widgets.png" width="628" alt="The Widgets tab: the weather, the drives and the timer"></td><td>

**Widgets.** Three things side by side. **Weather:** click "Town or city", type a place and
press Return; until then nothing is asked. It shows the temperature now, the
sky in words and what it feels like, today's low and high and the next three
days. A click on the temperature switches °C and °F. From
[Open-Meteo](https://open-meteo.com), when you open the tab, at most every 30
minutes (after a failure, sooner). **Drives:** how full they are, orange above 90 % (a click opens one in Finder, the eject
button ejects it). **Timer:** from 1 minute to 24 hours, with 5, 15, 25 and 45
a click away; while it runs, the island's edge shows how far it is. When it is over, **5 more min**
starts it once more.

</td></tr>
<tr><td width="56%"><img src="pictures/timer-closed.png" width="330" alt="The closed island showing a running timer"></td><td>

**The timer goes on while the island is closed**, which then shows the time
left. It survives a restart, and when it ends the Mac plays a short sound and
the island says so.

</td></tr>
<tr><td width="56%"><img src="pictures/wallpapers.png" width="628" alt="The Wallpapers tab: nine sections, one picture large and the section's others beside it"></td><td>

**Wallpapers.** Nine sections: Calm, Anime, Ghibli, Nature, Space, City and
Minimal (from Wallhaven: only pictures marked safe for work, at least as large
as your screen, up to 4K), Today (Bing's picture of the day and the days before it) and
Photos (Unsplash photos through Picsum). A click fetches the picture, cuts it
to your screen and puts it on every screen (the island's lower edge shows how
much of it is here); the one on your desktop has a
ring and a tick. The one under the pointer is shown large at the left. **Yours**, always the second card, puts your own wallpaper
back: Condu only remembers where it is and never copies or changes the file.
One that moves can't be put back; see [Questions](#questions). The round arrow
at the right makes the section on view give a new picture every day, also
while the island is closed; a screen you connect later gets it too, if an older
picture of Condu's is on it. Nothing is fetched before you open this tab for
the first time or switch that on in Settings.

</td></tr>
<tr><td width="56%"><img src="pictures/taskmgr.png" width="628" alt="The Task Manager tab: the processors' share large with its graph, and a list of apps with their processor and memory use"></td><td>

**Task Manager.** At the left how busy the processors are, with a graph of the last 60
readings, and memory, disks and network. Beside it the apps that use the most, by processor
or by memory (click the name; the bars follow it), each app with all its helpers counted
as one row, and a "Find an app" box. The Mac is measured once a second while
this tab is open and not at all otherwise. The × ends an app: it asks "End" or
"Cancel" first, End asks the app to quit the way its own Quit does (so it can
still ask you to save), and only if it is still there three seconds later
"Force end" is offered, which takes one more click. Only your own apps that
sit in the Dock can be ended, never Finder, the Dock or Condu itself, and
never a bare program.

</td></tr>
<tr><td width="56%"><img src="pictures/screentime.png" width="628" alt="The Screen time tab: today's total, seven bars for the last seven days and a list of apps"></td><td>

**Screen time.** How long each app was in front today, on a day you pick from
the seven bars, or over the last 7 days, and how long it ran behind the others
("+… background"). Today's total is compared with the whole of yesterday. Counted while the tab is switched on, with the island open
or closed; time the Mac slept or nobody was there (two minutes without keys or
mouse, unless a video or a call keeps the screen on) is not counted. Kept for
14 days as names of apps and minutes, nothing else. The bin forgets
everything, on the second click. **Settings, Tabs** switches the counting off
with the tab.

</td></tr>
<tr><td width="56%"><img src="pictures/notifications.png" width="628" alt="The Notifications tab: their number at the left, the notifications at the right"></td><td>

**Notifications.** What Notification Centre holds, one app's together, newest
first, and at the left how many there are. Rest the pointer on one for its two buttons:
the bell mutes its app's popups in the island (an orange bell stays on those), × takes it off
this list, also after Condu starts again. "Clear all" asks once more. Nothing
here changes Notification Centre itself: it is only read. **Off until you
switch it on** in the tab, because reading it needs Full Disk Access, which
only you can give in System Settings; the tab has a button that opens that
page. New ones pop up in the island once, and the closed island counts the
unread ones; one you read or dismiss in its app or in Notification Centre is
no longer counted. Condu's own reminders, event notes, ended timers and
messages are listed here too, under "Condu", with or without that permission.

</td></tr>
<tr><td width="56%"><img src="pictures/controls.png" width="628" alt="The Quick Controls tab: eight round buttons at the left, the volume and the sound outputs at the right"></td><td>

**Quick Controls.** Eight round buttons and the sound. **Wi-Fi** and **Bluetooth**
open their lists; **Dark mode** and **Microphone** (mute) are switches;
**Night Shift**, **Focus**, **Display** and **Battery** (which shows the
percent and "charging") open their page of System Settings, because macOS has
no public way to switch them. At the right the volume (drag the bar; its speaker mutes), and
the sound outputs: a click makes one the output in use. Dark mode is switched
through System Events, for which macOS asks you once (Automation); if it says
no, the tab says so and shows nothing as done. Your Mac is read while this tab
is open and not otherwise.

</td></tr>
<tr><td width="56%"><img src="pictures/controls-wifi.png" width="628" alt="The Wi-Fi list in Quick Controls: the joined network first, then the others in range, a switch at the left"></td><td>

**The Wi-Fi and Bluetooth lists.** Wi-Fi: the switch, and the networks in
range, the joined one first, each name once, looked for again every 8 seconds
while the list is open. macOS tells an app the names of networks only with the
Location permission: without it the list says so, and "Allow…" makes macOS
ask. Joining a network is not offered; "Wi-Fi settings" opens macOS' own
page. Bluetooth: your paired devices with Connect and Disconnect. macOS may
ask for Bluetooth the first time you open that list, and Condu does not touch
Bluetooth before. Bluetooth itself cannot be switched on or off from here.

</td></tr>
<tr><td width="56%"><img src="pictures/tools.png" width="628" alt="The Tools tab: two screenshot buttons and the last screenshots at the left, two pictures ready to convert and the formats to choose from at the right"></td><td>

**Tools.** **Screenshot:** **Area** opens macOS' own picker (drag
an area, press Space for a window, Esc to leave), **Screen** takes the whole
display the island is on, and ⌃⇧4 does the first from any app (`hotkey` under
`[screenshots]`; it is registered only while the Tools tab is switched on).
The island leaves the screen first, and the picture is taken 0.4 seconds
later. Pictures are taken by macOS' own tool, `screencapture`; Condu never
reads the screen itself. They are saved as "Screenshot 2026-12-18 at
03.45.12.png" in `Pictures/Screenshots` (**Settings, Tabs, Tools** has a menu to
choose another folder) and, with `copy = true` (the default), also put on the
clipboard; `sound = true` (also the default) plays macOS' camera sound. A
button opens the folder and the last three show as small pictures that open on a
click and can be dragged out. A popup says "Screenshot taken" or "No
screenshot" and why. Taking one needs the Screen Recording permission, see
[Permissions](#permissions). **Convert files:** drop files onto the island
while this tab is in front (on any other tab a drop still goes to the File
shelf), or press **Choose files**. Files of one kind are converted together; a
button offers each format, the island's edge shows the progress, **Cancel** stops it, and
the tab then says "Saved as …" with **Show it** (in Finder) and **More
files**. The original is only read, and the new file goes **next to it** under
a name nothing has yet ("report.pdf", then "report 2.pdf"): nothing is ever
overwritten. If that folder cannot be written to, the tab offers **Choose a
folder…**. What becomes several files (the pages of a PDF, a document, a scan
or slides as pictures, the sheets of a spreadsheet as CSV) gets a folder named
after the original.

</td></tr>
</table>

**What the converter can make.** All of it with macOS' own frameworks, and
nothing is asked of the internet.

| From | Into |
|---|---|
| Pictures (png, jpg, heic, tiff, bmp, gif, webp) | PNG, JPG, HEIC, PDF (several pictures become one PDF, a page each), TIFF, BMP; a scan of several pages (tiff) keeps them all |
| Sound (mp3, m4a, wav, flac, aac, aiff, caf) | M4A, WAV, FLAC |
| Video (mp4, mov, m4v, 3gp) | MP4, MP4 720p, M4A and WAV (the sound only) |
| Documents (docx, doc, rtf, odt, txt) | PDF, Word, Text, RTF, JPG and PNG (a picture of each page) |
| PDF | Text, JPG and PNG (a picture of each page) |
| Spreadsheets (xlsx, xls, xlsm, ods, csv) | PDF, Excel, CSV (a file for each sheet): **only with LibreOffice** |
| Presentations (pptx, ppt, pptm, ppsx, pps, odp) | PDF, PowerPoint, JPG, PNG: **only with LibreOffice** |
| A PDF into Word | **only with LibreOffice** |

Without LibreOffice in `/Applications` a spreadsheet or presentation shows "Needs
LibreOffice (free)" and one button, **Get LibreOffice**, which opens its download
page in your browser; a PDF is then not offered as Word. Condu itself asks the
internet nothing. What the converter cannot do:

- MP3 is shown dimmed: it can be read, not written ([why](#questions)).
- A Word file is read by macOS' own reader: text, fonts, colours, lists and
  simple tables survive; pictures inside it, headers and footers, footnotes
  and the page layout do not. In a PDF a table's row that is taller than a page
  may lose words.
- HTML and web archives are never read, because their reader could load
  things from the internet. A film or sound file is opened so that media it
  names elsewhere is never fetched.
- Sound comes out with at most two channels. A picture's own data (camera,
  place, date) is not carried over; its orientation is applied to the pixels.

## Settings

**Settings…** in the menu of the capsule icon opens a window that is light or dark
as your Mac is. Every change is written straight into `config.toml`, one key at a
time, so your comments and order in that file stay. Below a setting that needs a
permission from macOS it says whether that is there, with a button while it isn't.

<table>
<tr><td width="56%"><img src="pictures/settings-general.png" width="628" alt="The page General: the language, starting at login, the menu bar icon, which screen, and looking for updates"></td><td>

**General.** The language, starting when you log in, the menu bar icon, which
screen [the island](#the-island) is on, and [looking for updates](#updates). When there is
a newer Condu, this page says what it brings before you install it.

</td></tr>
<tr><td width="56%"><img src="pictures/settings.png" width="628" alt="The page Island: the open island with a song at the top, twelve sets of colours below it"></td><td>

**Island.** At the top stands the island itself, open or closed as you choose. It
follows a slider while you drag it; the real one changes when you let go. Below it:
its colours, the accent and the opacity; what it shows closed when nothing is going
on; its shape; hiding in fullscreen; how fast it opens and closes. **Fine tuning** holds its
sizes, with a button that puts them back. A size that does nothing on your Mac isn't
shown: beside a notch, the closed island is as large as the notch wants it. More in
[The island](#the-island).

</td></tr>
<tr><td width="56%"><img src="pictures/settings-tabs.png" width="628" alt="The page Tabs: the row of signs at the top, and the settings of Music below it"></td><td>

**Tabs.** At the top stands the island's own row of signs, with the tabs you switched
off faint in it. Click one for its settings; the switch beside its name says whether the
island shows it. What each tab can be set to is in the [table below](#each-tabs-settings).

</td></tr>
<tr><td width="56%"><img src="pictures/settings-popups.png" width="628" alt="The page Popups: a switch for each popup, and how long they stay"></td><td>

**Popups.** Which [popups](#the-island) show and for how long, and whether Condu answers the
volume keys in place of the Mac.

</td></tr>
<tr><td width="56%"><img src="pictures/settings-keys.png" width="628" alt="The page Keys and help: the keys for Search and for screenshots with a button to change them, then the keys of the open island"></td><td>

**Keys and help.** The two keys that work in every app. Click **Change** and press the
new ones, or ⌫ for none. Below them it lists the keys of the open island, and it opens this
guide. All of them are under [Keys](#keys).

</td></tr>
<tr><td width="56%"><img src="pictures/settings-permissions.png" width="628" alt="The page Permissions: what macOS lets Condu do, and a button beside what it does not"></td><td>

**Permissions.** Nothing is set here: it lists what macOS lets Condu do, what each is for,
and has a button beside what isn't allowed. Condu works without any of them
([Permissions](#permissions)).

</td></tr>
<tr><td width="56%"><img src="pictures/settings-about.png" width="628" alt="The page About Condu: what is new in this version, the data folder, config.toml, and the button that puts all settings back"></td><td>

**About Condu.** What the last version with something to tell brought,
[your data](#your-data)'s folder, `config.toml` and what is wrong in it.

**Back to the default settings** asks once more, then puts back every setting but
those of the clipboard: with less room its history would be cut. Your notes, tasks,
followed calendars and permissions stay. The settings you had are kept as
`config before.toml` in the data folder; to have them again, copy its text into `config.toml`.

</td></tr>
</table>

### Each tab's settings

The tabs that aren't in this table have only their switch.

| Tab | What you set there |
|---|---|
| **Music** | which player, the lyrics, and what the closed island shows of a song |
| **Search** | its [key](#keys), files, the row of your apps |
| **AI** | which assistants the tab shows |
| **Calendar** | the calendars you follow, the first day of the week, when an event is announced and with a sound or not |
| **Widgets** | the weather's place (by name, or by latitude and longitude) and unit |
| **Wallpapers** | a new wallpaper every day |
| **Tools** | the screenshots' [key](#keys), folder, copy and sound |
| **Clipboard** | whether a history is kept, how much of it, and copies from password managers |
| **Notifications** | whether the Mac's notifications are read, whether a new one shows on the closed island, and the apps you muted |

### The same in a file

Edit `config.toml` (**Settings, About Condu** opens
it) in any editor and the island follows at once. A typo never stops it: the
problem is listed on that page, and the default is used for that line. If the
file can't be read as a whole, the settings in force stay and nothing is
written into it until it is mended. Only in the file: the order of the tabs,
assistants of your own, colours of your own and the address of the updates.

**Every line of the file**, with what holds when it is not there; each one is
optional. A set of colours of your own (`[themes.…]`) is under
[The island](#the-island).

```toml
theme = "petrol"          # petrol, wallpaper, glass, mono, black, graphite, light, ocean, forest, sunset, rose, violet
# the tabs to show, in this order
panels = ["music", "search", "ai", "calendar", "todo", "notes", "widgets", "wallpapers", "tools",
          "shelf", "taskmgr", "screentime", "clipboard", "notifications", "controls"]

[general]
language = "system"       # or en, de, es, fr, hi, ja, ko, pt-BR, ru, tr, vi, zh-CN
start_at_login = false
show_menu_icon = true     # false: open Condu again from Applications to get to Settings
follow = "follow"         # follow (the pointer), primary or fixed (the one below)
fixed_screen = ""         # easiest picked in Settings, which writes it here
system_accent = false     # true: the Mac's accent colour; not in a set that has its own
updates = false           # true: look for a newer Condu once a day

[update]
# https address of the updates' file; empty: never looks
feed = "https://github.com/enesonmez/condu/releases/latest/download/update.json"

[island]
idle = "auto"             # auto (the clock, or the line where the icons can't be seen), clock, line, pill or hidden
shape = "auto"            # auto, hanging or floating
hide_in_fullscreen = true
music_title = false       # true: the song's title on the closed island
music_line = false        # true: stay a thin line while music plays
# opacity = 80            # 20 to 100; left out: as the colours have it
expanded_w = 660          # open: width, 520 to 1200
expanded_h = 260          # height, 200 to 600; on a notch 34 less, as the tabs stand beside it
radius_expanded = 28      # corners, 0 to 60
collapsed_w = 200         # closed: width, 110 to 600; the clock takes 172 at most; on a notch as wide as that needs
collapsed_h = 34          # height, 20 to 80; hanging, as tall as the menu bar
radius_collapsed = 17     # corners, 0 to 60
top_offset = 8            # floating only: the gap above it, 0 to 200
slim_w = 120              # the thin line: width, 20 to 600; on a notch it is the notch
slim_h = 6                # thickness, 2 to 12
hover_delay_ms = 250      # how long the pointer rests before it opens, 0 to 5000
collapse_delay_ms = 350   # and is away before it closes, 0 to 5000

[popups]
volume = true
take_volume_keys = true   # answer the volume keys itself; only with Accessibility
mic = true
caps_lock = true          # only with Accessibility
power = true              # the charger going in or out
bluetooth = true          # a device connects; by name once you used the Bluetooth list
bluetooth_gone = false
wifi = false
notifications = true      # only with [notifications] system = true
duration_ms = 1500        # 300 to 10000; a message of two lines stays three times as long

[music]
player = "auto"           # auto (the one that plays), music or spotify
lyrics = false            # true: ask LRCLIB for the lines of the song that plays

[notifications]
system = false            # true: read Notification Centre (needs Full Disk Access)
mute = []                 # apps whose notifications don't pop up, by name

[taskmgr]
sort = "cpu"              # cpu or memory

[search]
hotkey = "alt+space"      # "" for none
files = true              # false: apps, settings and sums only
apps = true               # false: no row of picked apps

[screenshots]
hotkey = "ctrl+shift+4"   # "" for none; registered only while the Tools tab is on
folder = ""               # empty: ~/Pictures/Screenshots; or a full path, or one starting with ~/
copy = true               # also put each screenshot on the clipboard (not above 24 MB)
sound = true              # play macOS' camera sound

[calendar]
event_reminders = true    # say so ten minutes before an event of a followed calendar
event_5_min = false       # five minutes before
event_start = true        # and when it starts
sound = true              # a sound with these and with your reminders
first_weekday = 0         # 0: as the region says; 1 is Sunday, 2 Monday … 7 Saturday

[widgets]
place = ""                # town or city for the weather; empty asks nothing
unit = "auto"             # auto, celsius or fahrenheit
# latitude = 38.72        # give both: then no name is needed or looked up
# longitude = -9.14

[wallpapers]
daily = false             # true: a new wallpaper every day
section = "calm"          # calm, anime, ghibli, nature, space, city, minimal, today or photos

[clipboard]
enabled = true
max_items = 200           # 10 to 2000
max_images_mb = 200       # 0 keeps no pictures
keep_private = false      # true: keep password managers' copies, sealed

[ai]
show = []                 # empty: all fourteen; or some, as ["chatgpt", "claude"]; ["none"] for none

[[ai.apps]]               # an example: there is none at first
name = "My assistant"
target = "https://example.com/"          # or the path of an app: "/Applications/Some.app"
```

## Keys

| Key | What it does |
|---|---|
| ⌥Space, in any app | Opens Search with the keyboard in its field; again closes it |
| ⌃⇧4, in any app | Closes the island and lets you pick an area or a window to take a picture of (while the Tools tab is switched on) |
| ↑ ↓ or Tab, in Search | Move through the results |
| Return, in Search | Opens the result; on a sum, copies the answer; while you pick your apps, ticks one |
| ⌘Return, in Search | Shows the file in Finder |
| Return, in Todo and Calendar | Adds the task or the reminder |
| ↑ ↓, in Calendar | A week back or on, while the line is empty |
| ← →, in Calendar | A day back or on, while the cursor is not in the line |
| Esc, in "Your calendars" | Goes back to the calendar |
| Return, in the weather's place field | Takes the place and asks for its weather |
| Esc, in the weather's place field | Leaves the field; the place stays as it was |
| Esc, in the Wi-Fi or Bluetooth list | Goes back to the buttons |
| Volume up, volume down and mute, in any app | Show the level in the island, with or without macOS' own popup: see [The volume keys](#the-island) |
| ⇧⌥ with a volume key (with the Accessibility permission) | A quarter of a step |
| Esc | Closes the island |

⌥Space is registered with macOS' own hot key service, which needs no
permission: Condu is told when the combination is pressed and sees no other
key. While Condu runs it is Condu's alone: another app that wants the same
combination doesn't hear it until Condu quits. Change it in
**Settings, Keys and help**: press **Change**, then the new keys. ⌫ is no key at all,
Esc leaves it as it is. A key needs ⌃, ⌥ or ⌘ with it, and ⌘ alone belongs to the apps.
In `config.toml` it is `hotkey` under `[search]` (`"ctrl+shift+k"`, for instance, or
`""` for none). If macOS refuses the combination (another app has it
for itself alone, or it is no combination at all), the island says so once; pick
another one.
The screenshot key is the same kind of key, and is changed in the same place; in the
file it is `hotkey` under `[screenshots]`.

The volume keys are different: macOS hands them only to an app you added under
Accessibility. What Condu is handed then is under [Permissions](#permissions).

## Permissions

**Every permission is optional, and Condu never brings up a permission
question on its own.** Where macOS has one, it comes when you press the button
for it: in the tab the table names, or "Allow…" in **Settings**. Each
belongs to one feature. Without it that feature
says so and says how to allow it; everything else works. Most of the app needs
none: Search asks the Mac's own index for file names in your home folder, the
clipboard history reads what you copy, the shelf and the clipboard list hand
files to the app you drag them into, the Wallpapers tab changes the desktop
picture the way any app may, the Task Manager measures the Mac, Screen time
is told which app is in front, and the volume, the sound outputs, the
microphone, the battery and whether Wi-Fi is on can be read and set by any
app.

| macOS permission | What it is for | When the question comes | Without it |
|---|---|---|---|
| **Automation**, for Music and for Spotify | the exact place in the song, the cover, the player's volume, and the buttons (play, next, seek) | macOS asks, once for each player, when you press "Allow…" in the Music tab or one of that player's buttons; opening the tab asks nothing | the tab shows title, artist and album from the player's own notices and says how to allow the rest; the buttons change nothing |
| **Automation**, for System Events | switching dark mode | macOS asks the first time you press the Dark mode tile | the tile says macOS did not let it; nothing is shown as switched |
| **Accessibility** | answering the volume and mute keys in place of macOS, the Caps Lock popup, and seeing where the menus of the app in front end and, on macOS 27, where the icons begin, so the closed island leaves them free | never: Condu does not ask and macOS does not offer. You add Condu yourself in System Settings, Privacy & Security, Accessibility (**Settings, Popups** and **Settings, Permissions** have a button that opens the page), Condu notices within a few seconds | macOS answers the keys as always; the island still shows the level when it changes. No Caps Lock popup. The closed island makes room for the menu bar's icons only, and on macOS 27 for nothing |
| **Full Disk Access** | reading Notification Centre, read only | never by Condu. You switch notifications on in the tab and add Condu yourself in System Settings, Privacy & Security, Full Disk Access (the tab and **Settings, Tabs, Notifications** have a button that opens the page) | the tab lists only Condu's own reminders and timers and says why |
| **Location** | the names of Wi-Fi networks, which macOS counts as your location. Condu asks macOS for no position, ever | macOS asks when you press "Allow…" in the Wi-Fi list | the list says that macOS does not tell the names; the Wi-Fi switch still works, and the popup says "Wi-Fi" in place of the name |
| **Bluetooth** | listing your paired devices, connecting and disconnecting one, their names in the popup | macOS asks when you open the Bluetooth list in Quick Controls; Condu does not touch Bluetooth before that, nor at the start while macOS would have to ask | the list says so and has a button that opens the page in System Settings; the popup says "Bluetooth" in place of the name, for keyboards, mice, headphones and speakers |
| **Keychain** (its own key only) | opening the sealed links of your calendars and private copies | in a copy with another signature, when you press **Unlock…**, paste a calendar's link or click a private copy | the calendars stay locked and are not read; nothing is lost |
| **Screen Recording** | screenshots. macOS' own screenshot tool, started by Condu, shows other apps' windows only if Condu has this permission; without it a picture would show the desktop picture and Condu's own windows only | macOS asks when you press **Area** or **Screen**, or use the screenshot key, and never when you only open the tab. Condu looks where the permission stands before every picture, and remembers nothing about it | no picture is taken; the tab says how to allow it and has a button that opens that page. macOS closes and reopens Condu before it counts the permission |

On macOS 27.3 and later **Accessibility** is called **System & App Protection
Override**; the page that kept the old name lists only assistive apps, such as
screen readers. Allow Condu for all apps: for some of them only, it does nothing
here. Before you can, macOS warns that your Mac can't protect your data from the
app, and has you confirm everything the permission could allow, from messages to
photos. It shows that to every app that isn't an assistive one; it says nothing of
what the app does.

macOS 27.3 also shows an indicator at the left of the menu bar's icons, and a click
on it lists the apps that use the permission. Condu is there for as long as it has
it. Below its name stand the keyboard and mouse, the apps whose menus it looked for
and those you clicked in; it changes nothing in them
([why they are listed](../SECURITY.md#the-event-tap)).

Accessibility is a broad permission, and Condu uses little of it: the media keys,
of which it acts on volume up, volume down and mute; the moment a modifier key
changes, of which it looks at Caps Lock; and where the menus of the app in front
and the icons are, not their names. Letters, digits and whatever you type are
never handed to Condu. When it listens and when it stops is in
[SECURITY.md](../SECURITY.md#the-event-tap).

One more question can come from macOS. With the **Wallpaper** colour set,
Condu reads your desktop's picture to take its colours. If that picture is in your Desktop, Documents or
Downloads folder, in iCloud Drive or on another drive, macOS asks whether
Condu may read that folder. Say no and the set looks like "Glass"; nothing
else changes. The Wallpapers tab avoids the question: it draws no card for a
wallpaper of yours that is in one of those places.

The same question can come from the Tools tab. A screenshot is saved in
`Pictures/Screenshots`, which needs none, but a converted file goes next to
its original, and if that is in your Desktop, Documents or Downloads folder,
iCloud Drive or on another drive, macOS may ask once whether Condu may use
that folder. That question has not been seen yet. Say no and the tab offers
**Choose a folder…**.

Two things are stored outside Condu's folder, and only if you ask for them. On
macOS 12 "Start when I log in" is a small file,
`~/Library/LaunchAgents/dev.condu.mac.plist`; from macOS 13 on macOS keeps that
itself. The other is a sealing key in your login Keychain, named "Condu key for calendar links and private copies"
("Condu clipboard key" if an earlier version made it). It is made
the first time something has to be sealed, which is when you follow a calendar
(its link is sealed) or when **Keep copies from password managers too** is on
(`keep_private`, off at first) and such a copy is made. Until then there is
no Keychain item.

macOS lets the Condu that made the key use it, and after an update from the
releases too (0.1.0 to 0.2.0 asked nothing). A copy with another signature, such as
one you build yourself, is another app to it. Your calendars are then
**locked**: the Calendar tab has a badge and a card with an **Unlock…** button, and only when
you press that (or paste another link, or click a private copy in the
Clipboard tab) does macOS ask whether Condu may use the key. Its window wants
the password of your login Keychain, usually your Mac's; you give it to macOS,
Condu does not see it. "Always Allow" may last only until you build again.
"Deny" loses nothing: the calendars stay locked until you try again.

You can take any permission back under System Settings, Privacy & Security.
macOS ties a permission to the app's signature. An update should therefore keep
it, but when you build Condu yourself it may have to be given again; Condu then
waits for your click as it did the first time. Condu never asks for an
administrator password, for any feature.

## What goes online

**Nothing, until you do one of the things in the first column.** This table is everything it asks. There
is no account and no tracking, and nothing about you or your files is sent.

| What you do | Who is asked, and when | What it gets |
|---|---|---|
| Paste a calendar's link into "Your calendars" | that link's own host (Google, Outlook, Todoist, or wherever the link points): once to check it, then at every start, every 30 minutes while Condu runs (after the Mac slept, soon after it wakes), and when you open the Calendar tab after 5 minutes or more; also when the time zone changes or you press "Unlock…", and up to five times a minute apart when the first read failed | the link itself, which is the request; nothing else |
| Type a place into the weather tile | [Open-Meteo](https://open-meteo.com) (`geocoding-api.open-meteo.com` once in each run for where the place is, then `api.open-meteo.com`): when you open the Widgets tab, at most every 30 minutes, or 20 seconds after a failure | the place's name, then its position rounded to two decimals |
| Open the Wallpapers tab | [Wallhaven](https://wallhaven.cc) (`wallhaven.cc`, `th.wallhaven.cc`, `w.wallhaven.cc`), [Bing](https://www.bing.com) (`www.bing.com`) or [Picsum](https://picsum.photos) (`picsum.photos`, which passes on to `fastly.picsum.photos`), whichever has the section on view: the day's list, its small cards, and a full picture when you click one | the section's fixed search words, and your screen's size and shape so the picture fits; nothing about you |
| Switch "a new wallpaper every day" on | the same service, for the chosen section: asked when Condu starts and when the day changes. The list is asked for once a day (Today's again after two hours, any after a failure), though Condu looks every hour and when you change Spaces. The day's picture is fetched once, and once more when a larger screen is connected | the same |
| Switch "Synced lyrics" on (`lyrics = true` under `[music]`, off at first) | [LRCLIB](https://lrclib.net) (`lrclib.net`): when the Music tab is opened while Music or Spotify has a song, and when another song starts while it is open; the answers for the last songs stay in memory, so a song that comes round again is not asked for twice; one nothing was found for is asked about again when the tab is opened | the song's title, artist, album and length |
| Play something in Spotify, once you have allowed Condu to ask it (the Music tab switched on) | Spotify's own picture hosts (`i.scdn.co`, or another name ending in `.scdn.co` or `.spotifycdn.com`), at the address Spotify itself gives for the cover: when a song with another cover starts, also while the island is closed, because it shows the cover then too (not while it is a thin line, `music_line = true`) | a request for that picture; nothing else |
| Switch "Look for updates" on (off at first) or press "Look now" | GitHub (`github.com`, which passes on to `release-assets.githubusercontent.com`), or the address you set: with the switch on, a minute after each start and once a day. The package's own host only when you press "Install and restart" | a request for the file; like every request it names the version of Condu |

Every request goes over https, without cookies or a sign-in, and names the app and
its version. As with any request, the service sees your internet address. The
rest of the rules, such as how large an answer may be, are in
[SECURITY.md](../SECURITY.md#network).

The cover of a song in Apple's Music does not come from the internet: Music
hands it over itself. Asking Music or Spotify what plays, Quick Controls, the
Task Manager, Screen time and Notifications stay on your Mac. So does everything the Tools tab does: screenshots and
converted files are made on your Mac with macOS' own tools and go nowhere
else.

Four things open your browser, which then goes online as it always does, and
only when you click them:

| What you click | What opens in your browser | What that site gets |
|---|---|---|
| "Search the web for …" in Search | `https://www.google.com/search?q=…` | the words you typed |
| A tile in the AI tab | that assistant's site | a visit; nothing from Condu |
| "Open Google", "Open Outlook" or "Open Todoist" in "Your calendars" | that service's own settings page, where its link is | a visit; nothing from Condu |
| "Get LibreOffice" in the Tools tab (shown only when LibreOffice is not installed) | `https://www.libreoffice.org/download/` | a visit; nothing from Condu |

The whole [privacy page](PRIVACY.md) is short, too.

## Your data

Everything Condu keeps for itself is in one folder:
`~/Library/Application Support/Condu/`. (What lies elsewhere is under
[Permissions](#permissions): a key in the Keychain and, on macOS 12, the
file that starts Condu at login.)
**Settings, About Condu** shows it in Finder.

| What | Where |
|---|---|
| [Settings](#settings) | `config.toml`, and as they were before you put them all back: `config before.toml` |
| Which tab was open last, which version of Condu ran, which newer one you were told of, and whether the tabs still wait to be chosen | `state.json` |
| Notes (at most 100) | `notes.json` |
| Tasks (at most 300) | `todos.json` |
| Reminders, until a week after their time, once they were said (at most 200) | `reminders.json` |
| The last 10 things opened from Search | `search.json` |
| The apps you picked for the row in Search | `apps.json` |
| Where the files on the shelf are (at most 60; never the files themselves) | `shelf.json` |
| What you copied: text (its first 100,000 characters), links and the paths of files (200 at first) | `clipboard.json` |
| Pictures you copied (200 MB at first; none above 24 MB) | `clipboard/` |
| The timer | `timer.json` |
| The calendars you follow (at most 8): name, colour and the link, sealed | `calendars.json` |
| Each wallpaper section's list for the day | `wallpapers/list-<section>.json` |
| The small cards of the pictures listed | `wallpapers/small/` |
| The pictures Condu put on your desktop, cut to your screen (the 12 newest, and whatever a screen shows) | `wallpapers/<picture>_<width>x<height>.jpg` |
| Where your own wallpaper is and how it was fitted (never the file itself); the last picture put up by "every day" | `wallpapers/kept.json` |
| Screen time, for 14 days: each app's name, where the app is (for its icon) and how long it was in front and behind | `screentime.json` |
| That you have opened the Bluetooth list (so Bluetooth may be asked): `{"bluetooth": true}`, nothing about any device | `controls.json` |
| Which notifications you closed in the tab: Notification Centre's number for each and when it came, nothing of what it says (forgotten once the centre lets it go) | `notices-closed.json` |

Two kinds of files are **not** in that folder, because they are yours: the
screenshots, in `~/Pictures/Screenshots` (or the folder you chose), and the
files the converter makes, each next to the file it was made from or in the
folder you picked. Condu writes them and then never touches them again; it
keeps no list of them. A conversion, a screenshot, a picture copied as TIFF and
an update pass through a temporary folder of Condu's own, which is removed when
the work ends (and one a quit left behind is removed the next time the Tools tab
starts, if it is more than a day old).

The events of the calendars you follow are kept in
memory only (from 62 days back to 400 days ahead) and are fetched again at the
next start; the weather is not kept either. **Nothing a notification says is
ever written to disk:** the list in the Notifications tab (at most 200) is in
memory and gone when Condu quits; only which ones you closed is kept, by
number and time. The same goes for what plays, its cover and
its lyrics, for what the Task Manager measures, and for the names of Wi-Fi
networks and Bluetooth devices. Screen time keeps nothing of what you did in
an app: no window, no title, nothing typed. A file with your own content that
Condu can't read is put aside with `.bad` at the end of its name instead of being
overwritten, and stays there until you delete it.

**About the clipboard history.** These files are ordinary files in your Library:
anything that can read your home folder can read what you copied, as with any
clipboard manager. What a password manager marks as private is not kept, unless
you switch on **Keep copies from password managers too**; it is then sealed. What
is taken, and when, is in [PRIVACY.md](PRIVACY.md#the-clipboard-history).
**Settings, Tabs, Clipboard** switches the history off, and the trash button in the tab
clears everything that is not pinned.

To remove Condu completely: switch off "Start when I log in" if you had it on,
quit Condu, delete `Condu.app` and delete that folder. If you ever followed a
calendar or kept private copies, also delete
"Condu key for calendar links and private copies" (or "Condu clipboard key") in
Keychain Access. A wallpaper Condu put up is a file in that folder: put your own back
first (the card "Yours", or System Settings), or the desktop is left pointing
at a file that is gone. If you gave Condu a permission, take it out of that
list under System Settings, Privacy & Security.

## Performance

Measured on a MacBook Air M2 with macOS 27.3.1, on 31 December 2026. 100% is one
core of the processor, as in Activity Monitor.

| | Memory | Processor |
|---|---|---|
| Closed, just started | 14 MB | 0.05% |
| The Task Manager open | 33 MB | about 2% |
| Closed, while a song plays | not measured | Condu 0%; macOS' window server, which moves the three bars, about 2% (rough: other measurements said up to 7%) |

**In daily use it is more.** The first time a tab is opened macOS sets memory
aside for drawing, and part of it stays. One copy in daily use stood at 55 MB
eighteen hours after its start, still at 0.1%. Copying a large picture takes
more for a moment: a 12-megapixel photo copied as TIFF went up to 126 MB. Part of
that is given back within a minute, and the rest once something else is copied:
macOS keeps the picture in Condu's memory for as long as it is on the clipboard.

**Why Condu's own line jumps when you open the Task Manager.** The first reading
still has some of the island's opening in it, which is drawn frame by frame;
the next ones settle. While the tab is open Condu reads every process and
draws the list again once a second. Scrolling draws more, so the line goes up
for as long as you scroll. Close the tab and the reading stops altogether.
Its line there counts [the whole Mac as 100%](#questions), not one core.

**Why it is quiet when closed.** A closed tab does no work, and nothing is drawn
until something changes. A few short looks still wake Condu. Once a
minute it draws the clock. The clipboard
history looks at the clipboard's change counter every 0.7 seconds, and Screen
time looks every 15 seconds which app is in front. Switch either off in
[Settings](#settings) and its timer is gone. For the volume keys and Caps Lock
Condu also looks every few seconds whether Accessibility was given, and once a
second while it is. While the displays sleep nearly all of this rests. With more than one screen, and the island set to follow the
pointer, it looks every 0.6 seconds which screen the pointer is on. The rest runs
only while you use it: a timer of yours (every second), calendars you follow
(every 30 minutes) and a new wallpaper every day (every hour).

How each number was taken, and what was tried and dropped, is in
[docs/footprint.md](footprint.md) (in Turkish). `make measure` takes the
closed island's numbers on your own Mac.

## Questions

**Which calendars work?** Any that gives you a private `https://` or
`webcal://` link to an iCalendar file. The tab has the steps for Google
Calendar, Outlook and Todoist. Google and Outlook were tried with real accounts;
Todoist is covered by made-up files only so far. Condu only reads: it cannot add or change an event. If it says the link is a web page,
you probably copied the calendar's public page instead of its secret address.

**Why can't it put my moving wallpaper back?** Condu puts your own wallpaper back
by giving macOS the file it showed before. For the ones that move (macOS 14 and
later) macOS names the same file to every app, whichever of them it is, so there
is nothing to go back to. Condu says so before it changes one: that takes a second
click, and the switch in Settings says it below. "Yours" then opens System Settings, Wallpaper, where you choose it again.

**Why is there no card for my own wallpaper?** If its file is in your Desktop,
Documents or Downloads folder, in iCloud Drive or on another drive, macOS
would ask you for permission before Condu could read it, and a small card is
not worth that question. "Yours" is still there, without a picture on it:
Condu does not read the file to put it back, it only tells macOS where it is.

**I changed the wallpaper on another Space and Condu did not notice.** macOS
changes only the Space in front and does not tell an app what the other Spaces
show. The tick in the tab and the "Wallpaper" colours go by the Space in
front. For the same reason a new picture of the day waits while an app is in
full screen (a film, say): that app has a Space of its own, which would take
the picture and drop it when the app leaves full screen. It goes up as soon as
you are back on your desktop.

**Why doesn't it show what plays in my browser?** macOS has no public way to
ask "what is playing on this Mac". Condu listens to the two players that
announce it themselves, Apple's Music and Spotify, and asks those two. A
video or a song in a browser tab is invisible to it, and it will not use a
private framework to change that.

**Why does the Task Manager say something else than Activity Monitor?** They
count differently. Condu adds up all the processes of an app: an editor or a
browser is often twenty of them, and Activity Monitor gives each a line of its
own. The memory of one process is the same measure in both. For the processor,
100% in Condu is the whole Mac, every core of it, both in a row and in the graph
at the top; in Activity Monitor's list 100% is one core. With eight cores an app
at 8% there is at 1% here. Condu's number is of the last second, so it also jumps
more.

**Why is there no graphics processor in the Task Manager?** macOS documents no
call that says how busy it is. Rather than read numbers from places nobody
documents, the tile is left out.

**Why can't it switch Bluetooth, Night Shift or Focus, or set the
brightness?** For the same reason: there is no public way for an app to do
it. Bluetooth's tile opens a list of your devices, the others the right page of
System Settings. Wi-Fi, dark mode, the
volume, the sound output and the microphone do have one and are switched in
place.

**Why can't it make an MP3?** macOS has no MP3 encoder and Condu bundles no
library (the app stays under 10 MB, with no third-party code). M4A, WAV and FLAC
are offered instead.

**Why does the converter want LibreOffice for spreadsheets and
presentations?** macOS has no reader for them. If the free LibreOffice is in
`/Applications`, Condu starts it on a copy of your file in its own work folder
and takes the result from there.

**Why isn't my ⌘⇧4 screenshot in the Clipboard tab?** macOS' own ⌘⇧3 and ⌘⇧4
only save a file; nothing is copied, so there is nothing for the tab to keep. Hold
⌃ as well (⌃⌘⇧4) and macOS copies the picture instead of saving it. Condu's own
key, ⌃⇧4, does both: it saves a file and copies the picture.

**Why does it ask for Screen Recording to take a screenshot?** Condu does not
read your screen: macOS' own tool takes the picture. But macOS shows that tool
other apps' windows only if the app that started it has the permission; without
it Condu takes no picture and says how to allow it.

**Can a conversion damage my file?** No. The original is only read, and the result
gets a name nothing has yet, even if another program makes a file by that name a
moment earlier.

**Does Screen time watch what I do?** Only which app is in front, and for how
long. It never looks at a window, a title, an address or anything you type, and
nothing of it leaves your Mac.

**Why are notifications off, and why Full Disk Access?** macOS gives apps no
way to list another app's notifications. They are in a file of macOS' own,
which Condu can open for reading only if you add it under Full Disk Access.
That is a lot to give for one tab, so the tab stays off until you switch it
on, Condu opens that file read-only and never writes to it, and nothing read
from it is kept on disk or logged. The file has no documented layout: on a
macOS that keeps it differently the tab says it can't read it. On macOS 26.3.1
it can.

**I allowed Accessibility and the volume keys still show macOS' popup.** Condu
notices within a few seconds. **Settings, Permissions** shows whether it is
there; if macOS' list says it is and Condu doesn't, see the next answer.

**macOS asks for a permission again and again, though it is switched on.** The
entry in System Settings belongs to an earlier build of Condu, and switching it
off and on doesn't renew it. Take Condu out of the list with "−" and allow it
anew when macOS asks. If you build Condu yourself, run `make signing` once (see
[Build it yourself](../README.md#build-it-yourself)), and this happens only one last time.

**What does the name mean?** Turkish "kondu" (it perched), and "conduct".

**Does it work on my Mac?** It should on any Mac with Apple silicon and macOS 12
or later, with or without a notch; on an Intel Mac it does not. What it has been
run on so far is under [Status](STATUS.md). If it misbehaves on yours, that is
exactly what we want to hear.

**macOS says the app is from an unidentified developer.** See
[A copy you downloaded](#a-copy-you-downloaded).

**Something is wrong.** Open an issue in this repository and say what you did,
what happened, your Mac model and your macOS version. Don't put anything
private in it.

## Not coming

- **A dock.** Condu does not replace, change or hide the macOS Dock: that is
  not an app's business on a Mac.
- **Space to preview a file.** macOS has Quick Look.
- **A setup program.** A Mac app is one folder; drag it to Applications.
