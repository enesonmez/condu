# Privacy

Last changed: 1 January 2027. Applies to Condu 0.4.0.

**In short:** Condu has no accounts, no ads and no tracking (telemetry).
Nothing about you reaches the people who make the app. Everything the app
keeps stays on your Mac, in a single folder. Condu asks nothing of the
internet until you ask it for something that lives there: a calendar you
follow by its link, the weather for a place you typed, wallpapers, the lyrics
of the song that plays, the cover of a song in Spotify, or whether a newer
Condu is out. Each request goes
straight to that service, carries no cookie and no account, and says nothing
about you or your files. The whole list is under "What goes online" below.

Condu also reads some things of your Mac: which app is in front (for Screen
time), what runs (while the Task Manager is open), what
plays in Music or Spotify, the Mac's own switches, and, only if you switch it
on and give the permission, your notifications. All of that stays on your
Mac, most of it only in memory. The Tools tab takes screenshots
(with macOS' own tool) and converts files; both stay on your Mac too, and the
results are files in your own folders, not in Condu's. Every macOS permission
is optional, and Condu never brings up a permission question on its own.

Four things are worth reading closely. The clipboard history is on by default
and keeps what you copy in ordinary files. A calendar's secret link is the
key to that calendar: Condu keeps it sealed and never shows or logs it.
Screen time is on by default and keeps which apps you used and for how long.
And the Notifications tab, which is off by default, needs the broadest
permission macOS has. Each has its own section below.

What is written here is what the code does. Nearly all the parts that need a
permission were also tried by hand, on one Mac; what was not is in the
[docs/STATUS.md](STATUS.md) under "Not proven yet".

## Today

### What is kept on your Mac

| What | Where | For how long |
|---|---|---|
| Your settings | `config.toml` | until you delete it |
| Your settings as they were, if you put them all back | `config before.toml`, `config before 2.toml`… | until you delete them |
| The name of the tab that was last open, the version of Condu that ran last, the newer one you were told of, and whether the tabs still wait to be chosen | `state.json` | until you delete it |
| The notes you write (at most 100) | `notes.json` | until you delete them |
| The tasks you write (at most 300) | `todos.json` | until you delete them |
| The reminders you write (at most 200) | `reminders.json` | until a week after their time, once they were said, or until you delete them |
| The last 10 things you opened from Search: for an app or a file its name and path, for a Settings page its name | `search.json` | until 10 newer ones push it out; one that no longer exists is dropped |
| The apps you picked for the row in Search: their names and paths | `apps.json` | until you take one out |
| Where the files you put on the shelf are (at most 60): paths only, never the files | `shelf.json` | until you take it off the shelf, or the file is gone |
| What you copied: text, links, the paths of copied files | `clipboard.json` | until newer copies push it out (200 entries at first), or you delete it; pinned entries stay |
| Pictures you copied, as PNG | `clipboard/` | as above, and at most 200 MB at first |
| The timer: what it was set to and when it ends | `timer.json` | until you delete it |
| The calendars you follow (at most 8): each one's name, colour and link; the link is sealed | `calendars.json` | until you remove the calendar from the list |
| The place you typed for the weather | `config.toml` (`place` under `[widgets]`) | until you clear it in Settings or in the file |
| Each wallpaper section's list of pictures for the day: the pictures' names at their service and their titles | `wallpapers/list-<section>.json` | until the next day's list replaces it |
| The small cards of the pictures listed | `wallpapers/small/` | until no section lists that picture any more |
| The pictures Condu put on your desktop, cut to your screen's size, as JPEG | `wallpapers/` | the 12 newest stay, and whatever a connected screen shows is never deleted; older ones are removed |
| Where your own wallpaper's file is and how it was fitted to the screen, for each screen; the name of the last picture put up by "a new wallpaper every day", and whether you have picked another since | `wallpapers/kept.json` | until you delete it |
| Screen time: for each day and app, the app's name and the milliseconds it was in front and it ran behind others; and for each app where it is on disk (for its icon) | `screentime.json` | 14 days; or until you press the bin in the tab twice |
| That you have opened the Bluetooth list: `{"bluetooth": true}` and nothing else | `controls.json` | until you delete it |
| Which apps' notifications should not pop up (their names), if you muted any | `config.toml` (`mute` under `[notifications]`) | until you unmute them |
| Which of Notification Centre's notifications you closed in the tab: the centre's number for each and when it came, nothing of what it says or which app sent it | `notices-closed.json` | until Notification Centre no longer holds that notification |
| The folder for screenshots, if you changed it | `config.toml` (`folder` under `[screenshots]`) | until you clear it |

All of it is in the `~/Library/Application Support/Condu/` folder, in plain
files (JSON, TOML, PNG, JPEG); they are not encrypted, with the two exceptions
named below (a calendar's link, and private clipboard copies if you keep
them). A `.json` file directly in that folder that Condu can't read is put aside
with `.bad` at the end of its name, and stays until you delete it. Outside the
folder Condu keeps only its key in your Keychain (see
[SECURITY.md](../SECURITY.md#secret-data)) and, on macOS 12 while "Start
when I log in" is on,
`~/Library/LaunchAgents/dev.condu.mac.plist`. Nothing else is kept. The app
writes no log file.

Two kinds of file are made by Condu but are **not in that folder and not
Condu's to keep**: your screenshots (in `~/Pictures/Screenshots`, or the folder
you chose) and the files you had converted (each next to the file it came
from, or in the folder you chose). They are ordinary files of yours. Condu
writes each one once, never changes or deletes it afterwards, and keeps no
list of them; the three small pictures the Tools tab shows are read from the
screenshots folder when the tab opens and dropped when it closes. See
"Screenshots and converting files".

Not kept at all: the events of the calendars you follow (they are held in
memory, from 62 days back to 400 days ahead, and fetched again at the next
start), the weather, and where your place is. Your own wallpaper's file is
never copied, moved or changed; only its path is remembered.

Also never written to disk, and gone when Condu quits: your notifications
(at most 200 in the tab's list); what plays, its cover and its lyrics; what the
Task Manager measured; the names of Wi-Fi networks and of Bluetooth
devices; the volume, the battery and the other switches.

### The calendars you follow

- **The link is a secret.** Whoever has it can read that calendar. Condu takes
  it from the clipboard when you press **Paste link** and writes it to disk only
  sealed, with a key in your login Keychain. It is not shown after it was pasted
  and never written to the debug output. If macOS has to ask you whether Condu may
  use the key, it does so only after a click of yours. The key and the
  sealing are described in [SECURITY.md](../SECURITY.md#secret-data).
- **Read only.** Condu asks for the calendar file and reads it. It never
  writes to a calendar and has no way to.
- **What leaves your Mac:** a request for that link, to the link's own host, at
  the times under "What goes online". Nothing from the calendar is sent anywhere
  else.
- **While you follow no calendar,** nothing is asked and no timer runs.
  Removing a calendar from the list (its x) forgets its link and its events.

### The clipboard history

- **On by default.** **Settings, Tabs, Clipboard, Keep what I copy** switches it off
  (`enabled = false` under `[clipboard]`). While it is off, nothing you copy is
  looked at or kept; what was kept before stays until you clear it.
- **What it takes:** text (at most 100,000 characters of one copy), links,
  pictures and the paths of copied files, while Condu runs. It notices a copy
  by looking at the clipboard's change counter every 0.7 seconds. What was on
  the clipboard before Condu started, or while the history was off, is not
  taken. A picture an app copies as TIFF lies in a file of its own in Condu's
  temporary folder for the moment it takes to make the PNG that is kept, and
  is removed then.
- **What it leaves alone:** a copy that a password manager marks as private
  (the `org.nspasteboard` "concealed" marker, and 1Password's own) is not kept
  at all. A copy an app marks as passing or machine-made ("transient",
  "auto-generated") is never kept.
- **Keeping private copies is your choice.** With **Keep copies from password
  managers too** on (`keep_private`, off at first) such text is kept, sealed in
  the same way as a calendar's link and shown as dots. A private picture or list
  of files is still not kept at all. Until something has to be sealed, Condu
  puts nothing into your Keychain.
- **Everything else is not sealed.** A password you copy from somewhere that
  does not mark it (a text file, a web page) is kept like any other text.
  It lies in ordinary files with your usual file permissions: anything on your
  Mac that can read your home folder can read them. That is why private copies
  are left out at first, and why the history can be switched off. Delete an
  entry with its x button, or everything unpinned with the trash button.
- **Limits:** `max_items` (200 at first, 10 to 2000) and `max_images_mb` (200
  at first; 0 keeps no pictures); a picture above 24 MB is not kept. The oldest
  unpinned entries go first.

### Screen time

- **On by default,** because the Screen time tab is one of the tabs a new
  Condu shows. **Settings, Tabs** switches the tab off, and with it the
  counting. What was counted stays until 14 days have passed or you press the
  bin in the tab (twice, within three seconds), which forgets everything.
- **What is read:** macOS tells Condu when another app comes to the front,
  and when the Mac sleeps, wakes or the screen goes off. At those moments,
  and every 15 seconds while the screen is on, Condu asks which app is in
  front (its name and where the app is), which apps with a place in the Dock
  are running (their names; only at every fourth look), how long no key or mouse was touched (a number
  of seconds, not what was touched), and whether something keeps the screen
  on, such as a video or a call (yes or no).
- **What is kept:** per day and app, the name and the milliseconds in front
  and behind; per app, the path of the app, so its icon can be drawn. See the
  table above.
- **What is never read:** a window, a window's title, a document's name, a
  web address, anything typed. Condu does not know what you did in an app,
  only that it was in front.
- Time while the Mac slept, or while nobody touched it for two minutes and
  nothing kept the screen on, is not counted. Condu itself, the login window
  and the screen saver are not counted as apps.
- Nothing of it is sent anywhere.

### What plays

- Apple's Music and Spotify each send a notice to every app on the Mac when
  what they play changes. Condu listens to those two notices while the Music
  tab is switched on, with the island open or closed, and takes from them the
  song's title, artist and album, its length and whether it plays. No
  permission is involved and Condu asks nothing.
- **A player is asked itself only after you have allowed it,** with "Allow…" or
  one of the player's buttons; macOS calls the permission "Automation". From
  then on Condu asks the player that runs what it plays, where playback is, how
  loud it is and for the cover, and tells it to play, pause, skip, seek or
  change its own volume when you press that. Say no, and Condu keeps to the
  notices. How a player is asked, and that none is ever started, is in
  [SECURITY.md](../SECURITY.md#apple-events).
- Nothing about any song or player is kept. (A `music.json` left by an earlier
  version is deleted.)
- Two things about a song go online: its title, artist, album and length if you
  switch "Synced lyrics" on, and with Spotify the request for its cover. Who is
  asked, and when, is under "What goes online".
- What plays in a browser is not seen at all: macOS has no public way to ask.

### Screenshots and converting files

- **A screenshot is taken by macOS' own tool,** `screencapture`, which Condu
  starts when you press **Area** or **Screen** in the Tools tab, or use the
  screenshot key (⌃⇧4 at first; it is registered only while the Tools tab is
  switched on, and through it Condu sees no other key). Condu itself never
  reads your screen: it receives a file. The picture is saved in
  `~/Pictures/Screenshots` (or `folder` under `[screenshots]`) and goes
  nowhere else. With `copy = true` under `[screenshots]` (the default) it is
  also put on the clipboard; **Condu's own clipboard history then keeps that
  copy like any other picture you copy** (if the history is on), in
  `clipboard/`, until it is pushed out or you delete it. Switch `copy` off in
  **Settings, Tabs, Tools** if you don't want that.
- **Screen Recording.** macOS lets its tool show other apps' windows only if
  Condu has this permission; without it Condu takes no picture. macOS asks only
  after a click or a key of yours: see
  [SECURITY.md](../SECURITY.md#macos-permissions).
- **Converting files.** You give Condu the files (a drop on the island while
  the Tools tab is in front, or macOS' file window). Condu reads them and saves
  the new file next to the original, which is never changed. Nothing about a
  file, its name or its content goes online, and nothing of it is kept or
  logged: the file names you gave are held in memory while the tab shows them,
  and the work is done in a temporary folder that is removed afterwards. How it
  is done is in [SECURITY.md](../SECURITY.md#the-converter).
- **LibreOffice,** if you have it in `/Applications`, is started by Condu to
  convert a spreadsheet, a presentation or a PDF into Word, on a copy of the
  file. It is another program with its own privacy rules (see "What goes
  online").
- For a file in your Desktop, Documents or Downloads folder, in iCloud Drive or
  on another drive, macOS may ask once whether Condu may use that folder: see
  [SECURITY.md](../SECURITY.md#macos-permissions).

### Notifications

- **Off by default.** The tab asks "Show your Mac's notifications here?" and
  nothing is read until you press "Switch on" (`system = true` under
  `[notifications]`). It then needs **Full Disk Access**, which only you can
  give, in System Settings. That permission is much broader than this one
  tab: it lets an app read files macOS otherwise guards. Condu uses it for
  one file, the one in which macOS keeps Notification Centre, and for
  nothing else.
- **Read only.** Closing a notification in the tab, or "Clear all", takes it off
  Condu's list; Notification Centre itself is not changed. How that file is read
  is in [SECURITY.md](../SECURITY.md#reading-notification-centre).
- **What is read:** for the newest 200 notifications, which app sent it, its
  title, subtitle and text, and when it came. They are shown in the tab, the
  newest one is shown once as a popup in the island (unless you muted that
  app, or switched "Show a new one on the closed island" off under
  **Settings, Tabs, Notifications**), and
  the closed island shows how many are unread.
- **What is kept:** the list is in memory only. To disk go only which ones you
  closed in the tab, so that they stay closed after Condu starts again, and the
  apps you muted; the table above says what is written of each. Nothing of a
  notification goes into the debug output or into what the tests can read (those
  get counts only).
- The file is read again when macOS changes it and when you open the tab.
- Condu's own reminders, event notes and ended timers are listed in the same
  tab under "Condu", whether or not the rest is switched on. They are not
  kept either.
- Switch it off again with **Settings, Tabs, Notifications, Show the Mac's
  notifications**; the list is emptied at once. Take Full Disk Access back in
  System Settings.

### The Task Manager

- **Only while its tab is open.** Once a second Condu then reads how busy the
  processors are, how much memory is used, how many bytes the disks and the
  network moved, and for each running program of yours its path, its
  processor time and its memory. The names macOS shows for running apps are
  asked for when the tab opens, when other apps run than before, and every
  five seconds.
  Programs of other users cannot be read and are left out.
- When the tab closes, everything measured is dropped. Nothing is kept on
  disk and nothing is sent anywhere.
- **Ending an app** happens only when you press its × and confirm it. Which apps
  can be ended, and how, is in [SECURITY.md](../SECURITY.md#ending-an-app).

### Quick Controls and the popups from your Mac

- **While the Quick Controls tab is open** Condu reads the volume and
  whether it is muted, the names of the sound outputs, whether the microphone
  is muted, whether Wi-Fi is on and the name of the network you are on,
  whether the Mac is in dark mode, and the battery's percent and whether it
  charges. With the Wi-Fi list open it also looks for the networks in range
  every 8 seconds. With the tab closed, the tab reads nothing.
- **For the popups,** Condu listens for changes of the volume, the microphone
  and the charger for as long as their popup is switched on under
  **Settings, Popups** (they are on at first), and of Wi-Fi only if you
  switch that popup on (off at first). Listening means macOS tells Condu when
  it changed; nothing is recorded.
- **Names of Wi-Fi networks** are something macOS counts as your location: it
  gives them to an app only with the Location permission. Condu never asks macOS
  where you are, and the names are neither kept nor sent. Without the permission
  Condu still knows whether a network is joined, not which.
- **Bluetooth** is not touched until you open the Bluetooth list for the first
  time and allow it. After that Condu reads the names and addresses of your
  paired devices and whether each is connected, while the tab is open and for
  the "device connected" popup. Only the fact that you opened the list is kept
  (`controls.json`).
- **Until Bluetooth is allowed, for that popup,** Condu looks at macOS' list of
  connected keyboards, mice and the like and at the sound devices, which need no
  permission, only to see whether one that is connected over Bluetooth came or
  went. It tells them apart by the number macOS lists for them, which is held
  in memory only; their names are not read for this. Nothing is looked at with
  both Bluetooth popups switched off.
- When macOS asks for Location and for Bluetooth is in
  [SECURITY.md](../SECURITY.md#macos-permissions).
- What Condu changes on your Mac, and only when you press it, is in
  [SECURITY.md](../SECURITY.md#what-the-app-changes-outside-its-own-folder-today).

### The volume keys and Caps Lock

- To answer the volume keys in place of macOS, and to notice Caps Lock,
  Condu needs the **Accessibility** permission, which it never asks for: you add
  Condu yourself in System Settings. Without it Condu sees no key pressed
  outside its own fields, apart from its own ⌥Space and ⌃⇧4.
- With it, and only while a popup that needs it is switched on under
  **Settings, Popups**, macOS hands Condu the media keys and the changes of the
  modifier keys. It acts on volume up, volume down, mute and Caps Lock only.
  **The letters, digits and everything else you type are never handed to
  Condu,** and nothing about any key is kept or sent. How this is made sure of
  is in [SECURITY.md](../SECURITY.md#the-event-tap).

### What the app looks at

- The measurements of your screens (is there a notch, how tall is the menu
  bar).
- **Where the menu bar's menus and icons are,** when they move, the app in front or the
  Space changes: the closed island leaves them free. Only their place and
  size is read, never a name or what a menu holds, and nothing is kept. The
  menus of the app in front are read only with the Accessibility permission.
  On macOS 27 the icons too are read only with it, and only from where on the bar is in use.
- The size of the windows on screen, and which app they belong to: the island
  hides while an app is full screen, and stays open while you pick an emoji in
  macOS' own window. Window names and contents are not read. (A
  screenshot is the one time something looks at what is on your screen, and
  that is macOS' own tool, started by you.)
- Whether the pointer is over the island; whether somewhere else was clicked
  while the island is open.
- Your Mac's language and accent colour.
- **In Search:** the names of the apps in the Applications folders, and, for
  what you type, the names and places of files in your home folder, asked from
  the Mac's own index (Spotlight's), at most 60. Nothing inside a file is read, and your
  Library, hidden files and the insides of apps are left out. `files = false`
  under `[search]` switches the file part off. What you type is not kept;
  only what you open from the list is (see the table above).
  If you picked apps for the row, which of those run is looked up when the tab
  opens, and not kept.
- **In the File shelf, Search and AI tabs:** the icon of a file or app that is
  shown, and whether it is still where it was.
- **In the Widgets tab:** the names, sizes and free space of your drives.
- **The clipboard,** as described above; and once, whatever the history is set
  to, when you press **Paste link** in "Your calendars": the text on the
  clipboard is taken as the link.
- **Your desktop's picture:** which file each screen shows and how it is
  fitted, when the Wallpapers tab is opened, when "a new wallpaper every day"
  is on, and when the "Wallpaper" colour set is chosen. With that colour set
  the picture is also read, made small (64 by 64) and looked at for its main
  colour (when Condu starts, when Condu changed the picture, when the Space
  changes, when the Mac wakes). The Wallpapers tab reads your own wallpaper only
  to draw its card. For a picture in a folder macOS guards, such as Desktop,
  macOS asks you first, or it is left unread: see
  [SECURITY.md](../SECURITY.md#macos-permissions).
- **The size of your largest screen in pixels:** pictures are cut to it.
- **Whether the Mac is locked:** when the island has something to say, and when
  another app comes to the front, Condu looks whether macOS' login window is in
  front (yes or no); a reminder then waits until you are back.
- **⌥Space, and ⌃⇧4 while the Tools tab is on:** macOS tells Condu when that
  one combination is pressed. Through
  this Condu sees no other key, and it listens to no typing outside its own
  fields. (With the Accessibility permission it is also handed the volume
  keys and Caps Lock; see the section above.)
- **Which app is in front, what runs, what plays, the Mac's switches, and
  your notifications if you switch them on:** as described in the five
  sections above. **The files you give the converter,** and the folder beside
  each one, as described in "Screenshots and converting files".
- **The icons of apps** shown in the Task Manager, Screen time and
  Notifications tabs, and where those apps are.

Apart from what the table above lists, none of this is recorded. Only what the
next section names leaves your Mac.

### What goes online

Nothing, until you do one of the things in the first column. This is every
request today's Condu can make:

| What you do | Who is asked | When | What it gets |
|---|---|---|---|
| Paste a calendar's link | the link's own host (Google, Outlook, Todoist, or wherever it points) | once to check it; then at every start, every 30 minutes (after the Mac slept, soon after it wakes), when the Mac's time zone changes, after "Unlock…", and when the Calendar tab is opened after 5 minutes or more; one that has not answered since the start, a minute later, up to five times | a request for that link |
| Type a place for the weather | [Open-Meteo](https://open-meteo.com): `geocoding-api.open-meteo.com`, `api.open-meteo.com` | the name once per run of Condu; the weather when the Widgets tab is opened, at most every 30 minutes (after a failure, again after 20 seconds) | the place's name; then its position, rounded to two decimals |
| Open the Wallpapers tab on a section | [Wallhaven](https://wallhaven.cc) (`wallhaven.cc`, `th.wallhaven.cc`, `w.wallhaven.cc`) for Calm, Anime, Ghibli, Nature, Space, City and Minimal; [Bing](https://www.bing.com) (`www.bing.com`) for Today; [Picsum](https://picsum.photos) (`picsum.photos`, which passes on to `fastly.picsum.photos`) for Photos | the day's list once a day (Today's can be asked again after two hours), the small cards that are not on disk yet, and a full picture when you click one | the section's fixed search words (never anything you typed), the day's page number, and your screen's size and shape |
| Switch "a new wallpaper every day" on | the service of the chosen section | looked at when Condu starts, every hour, when the day changes and, if something is still missing then (or, for Today, after two hours), when you change Spaces (after a failure, 20 seconds later at the earliest; never while an app is in full screen); the day's picture is fetched once, and once more when a larger screen is connected | the same |
| Switch "Synced lyrics" on (**Settings, Tabs, Music**; off by default) | [LRCLIB](https://lrclib.net) (`lrclib.net`) | when the Music tab is opened while Music or Spotify has a song, and when another song starts while it is open; answers for the last songs stay in memory; a song LRCLIB gave no answer for is asked about again when the tab is opened | the song's title, artist, album and length |
| Allow Condu to ask Spotify, with the Music tab switched on | Spotify's own picture hosts: `i.scdn.co`, or another name ending in `.scdn.co` or `.spotifycdn.com` | when a song from Spotify with another cover than the last one shows, whether the tab is open or not: the closed island shows the cover too. Not while the closed island stays a thin line (`music_line = true`); then, and when one didn't come, when the tab is opened | a request for the cover's picture, at the address Spotify itself gave |
| Switch "Look for updates" on (**Settings, General**; off by default), or press "Look now" there; neither with an empty address (`[update] feed`) | GitHub (`github.com`, which passes on to `release-assets.githubusercontent.com`), or the host of the address you set; after "Install and restart", the host the feed's file names for the package (that address is not part of what is signed; the package is tied to the feed by its size and hash) | with the switch on, a minute after each start and then once a day; with "Look now", at once; the package only when you press "Install and restart" | a plain request for the file: no number or name of your Mac, but, as in every request, the version of Condu that asks. What a new version brings comes in that file in every language, so nobody is told yours |

With `latitude` and `longitude` given under `[widgets]`, the name is not sent;
only the position is.

Nothing you typed goes to the picture services. With lyrics on, LRCLIB learns
which songs you had the Music tab open for; that is why it is off until you ask
for it.

Every request goes over https. Beside what the table names, it carries the app's name and
version, and no cookie, no sign-in and not the languages your Mac prefers. As with every request on the internet, the service
sees your internet address, and its own privacy rules apply to what it does with that. What
each request carries, and how that is made sure of, is in
[SECURITY.md](../SECURITY.md#one-way-out-net).

A service may pass a request on to another address, as Picsum does (see the
table). Condu sends there no more than it sent to the first; what it follows
at all is in [SECURITY.md](../SECURITY.md#network).

Five things open a page in your browser, only when you click them, and the
browser then connects as it always does:

| What you click | What opens | What that site gets |
|---|---|---|
| "Search the web for …", the last row in Search | `https://www.google.com/search?q=` and your words | the words you typed, and what a browser always sends |
| A tile in the AI tab | that assistant's site (or the app or site you added yourself) | a visit; nothing from Condu |
| "Open Google", "Open Outlook" or "Open Todoist" in "Your calendars" | that service's own settings page | a visit; nothing from Condu |
| "Get LibreOffice" in the Tools tab, shown only when LibreOffice is not installed | `https://www.libreoffice.org/download/` | a visit; nothing from Condu |
| "Open" beside "The guide" or "Every change" in Settings, and "Every change" on the island's page about a newer Condu | this project's pages on GitHub | a visit; nothing from Condu |

The Tools tab asks the internet nothing itself. LibreOffice, which it starts for
spreadsheets, presentations and a PDF into Word, is another program: it may load
what a file names, such as a linked picture, from the internet. That has not
been tried, and Condu does not stop it.

## What you can do

- Switch off any tab under **Settings, Tabs**. A tab that is off does nothing:
  with the Clipboard tab off the clipboard is not watched, with the Search
  tab off ⌥Space is not registered, with the Tools tab off the screenshot key
  is not registered and no file is taken, with the Calendar tab off no calendar is
  fetched, with the Widgets tab off no weather is asked for, with the
  Wallpapers tab off no picture is fetched or put up, with the Screen time
  tab off nothing is counted, with the Music tab off no player is listened
  to or asked and no lyrics are fetched, and with the Notifications tab off
  Notification Centre is not read. (The popups from your Mac are switched
  under **Settings, Popups**, not with a tab.)
- Stop any of the requests on its own: remove a calendar from "Your
  calendars", clear **Place for the weather** under **Settings, Tabs, Widgets**,
  switch "a new wallpaper every day" off, switch "Synced lyrics" off, switch
  "Look for updates" off under **Settings, General**. Spotify's covers stop when you
  take back Automation for Spotify.
- Forget what Screen time counted with the bin in its tab; switch the Mac's
  notifications off under **Settings, Tabs, Notifications**.
- Choose where screenshots go, whether they are also put on the clipboard and
  whether the camera sound plays under **Settings, Tabs, Tools**. The screenshots and
  converted files are yours: delete them like any other file.
- Switch off the clipboard history, the file part of Search, or the Search
  key, each on its own (see above).
- Take back macOS permissions at any time under System Settings, Privacy &
  Security (Automation, Accessibility, which macOS 27.3 calls System & App
  Protection Override, Full Disk Access, Location Services,
  Bluetooth, Screen Recording). Condu works without any of them; only that feature then says
  what it is missing.
- Delete the data folder: `~/Library/Application Support/Condu/`. The app
  starts with empty settings the next time it opens.
- To remove the app completely, follow the steps in the
  [guide](GUIDE.md#your-data): a key in your Keychain, a wallpaper and macOS'
  permissions are outside the data folder.

## Questions

Use the repository's issues. Put nothing private in an issue: anyone can read
it. For security vulnerabilities, see [SECURITY.md](../SECURITY.md).
