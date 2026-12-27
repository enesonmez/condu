# Privacy

Last changed: 27 December 2026. Applies to Condu 0.1.0 (an unreleased
development version).

**In short:** Condu has no accounts, no ads and no tracking (telemetry).
Nothing about you reaches the people who make the app. Everything the app
keeps stays on your Mac, in a single folder. Condu asks nothing of the
internet until you ask it for something that lives there: a calendar you
follow by its link, the weather for a place you typed, wallpapers, the lyrics
of the song that plays, the cover of a song in Spotify. Each request goes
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
[README](README.md#status) under "Not proven yet".

## Today

### What is kept on your Mac

| What | Where | For how long |
|---|---|---|
| Your settings | `config.toml` | until you delete it |
| The name of the tab that was last open | `state.json` | until you delete it |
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
folder Condu keeps only its key in your Keychain (see "The calendars you
follow") and, on macOS 11 and 12 while "Start when I log in" is on,
`~/Library/LaunchAgents/dev.condu.mac.plist`. Nothing else is kept. The app
writes no log file.

Two kinds of file are made by Condu but are **not in that folder and not
Condu's to keep**: your screenshots (in `~/Pictures/Screenshots`, or the folder
you chose) and the files you had converted (each next to the file it came
from, or in the folder you chose). They are ordinary files of yours. Condu
writes each one once, never changes or deletes it afterwards, and keeps no
list of them; the two small pictures the Tools tab shows are read from the
screenshots folder when the tab opens and dropped when it closes. See
"Screenshots and converting files".

Not kept at all: the events of the calendars you follow (they are held in
memory, from 62 days back to 400 days ahead, and fetched again at the next
start), the weather, and where your place is. Your own wallpaper's file is
never copied, moved or changed; only its path is remembered.

Also never written to disk, and gone when Condu quits: your notifications
(the tab's list, at most 200, is in memory only; only which you closed is
kept, as above); what plays, its cover and
its lyrics; what the Task Manager measured; the names of Wi-Fi networks and
of Bluetooth devices; the volume, the battery and the other switches.

### The calendars you follow

- **The link is a secret.** Whoever has it can read that calendar. Condu takes
  it from the clipboard when you press **Paste link**, seals it with AES-GCM
  before it is written, and keeps it in `calendars.json`. The key is in your
  login Keychain, under the name "Condu key for calendar links and private copies"; it is made the first time something is sealed. After an update
  macOS asks you before Condu may use it again, and only once you press
  **Unlock…**, paste a calendar's link or click a private copy.
  The link is not shown on screen after it was pasted and is never written to
  the debug output.
- **Read only.** Condu asks for the calendar file and reads it. It never
  writes to a calendar and has no way to.
- **What leaves your Mac:** a request for that link, to the link's own host
  (Google, Outlook, Todoist, or wherever it points): once when you paste it,
  then at every start, every 30 minutes while Condu runs, and when you open the
  Calendar tab and the last time was 5 minutes ago or more. A `webcal://`
  link is asked over https. Nothing from the calendar is sent anywhere else.
- **While you follow no calendar,** nothing is asked and no timer runs.
  Removing a calendar from the list (its x) forgets its link and its events.

### The clipboard history

- **On by default.** **Settings, Clipboard, Keep what I copy** switches it off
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
  managers too** on (`keep_private`, off at first) such text is sealed with
  AES-GCM before it is written, shown as dots in the list and never searched.
  Only text: a private picture or list of files is still not kept at all.
  The key is kept in your login Keychain as "Condu key for calendar links and private copies", so another
  account cannot read what was sealed, and Condu's files alone, copied to
  another Mac, do not open: the key is not among them (what happens to the
  Keychain itself on a new Mac is in [SECURITY.md](SECURITY.md#secret-data)).
  Until something has to
  be sealed (such a copy, or the link of a calendar you follow), Condu puts
  nothing into your Keychain.
- **Everything else is not sealed.** A password you copy from somewhere that
  does not mark it (a text file, a web page) is kept like any other text.
  Anything on your Mac that can read your home folder can read these files.
  Delete an entry with its x button, everything unpinned with the trash
  button, or
  switch the history off.
- **Limits:** `max_items` (200 at first, 10 to 2000) and `max_images_mb` (200
  at first; 0 keeps no pictures). The oldest unpinned entries go first.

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
- **A player is asked itself only after you have allowed it.** macOS puts that
  question when you press "Allow…" in the Music tab or in Settings, or one of
  the player's buttons, not when the tab opens. From then on Condu asks the
  player that runs where playback is, how loud it is and for the cover, and tells it
  to play, pause, skip, seek or change its own volume when you press that.
  This goes through Apple events; the permission is macOS' "Automation", one
  for each player. Say no, and Condu keeps to the notices.
- A player that is not running is never addressed, so Condu never starts
  Music or Spotify.
- Nothing about any song or player is kept; whether a player may be asked is
  looked up at macOS each time. (A `music.json` left by an earlier version is
  deleted.)
- **With "Synced lyrics" on** (off by default) the title, artist, album and
  length of each song that starts are sent to LRCLIB to get its lines; see
  "What goes online". **With Spotify,** once you have allowed Condu to ask it,
  the cover of each new song is fetched from the address Spotify gives, on
  Spotify's own picture hosts: also with the tab closed, because the closed
  island shows the cover.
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
  **Settings, Tools** if you don't want that.
- **Screen Recording.** macOS lets its tool show other apps' windows only if
  Condu has this permission; without it a picture would show only the desktop
  picture and Condu's own windows, so Condu takes none and says so. Condu looks
  where the permission stands before each picture and remembers nothing about
  it. macOS' question comes only when you press a screenshot button, use the
  key or press "Allow…" in Settings, never when you merely open the tab. No
  other feature uses the permission.
- **Converting files.** You give Condu the files (a drop on the island while
  the Tools tab is in front, or macOS' file window). Condu reads them, makes
  the new file with macOS' own frameworks inside the app, and saves it next to
  the original under a name nothing has yet. The original is never changed
  and no file is overwritten. Nothing about a file, its name or its content
  goes online, and nothing of it is kept or logged: the file names you gave
  are held in memory while the tab shows them. While a conversion runs, its
  work is done in a temporary folder of Condu's own that is removed afterwards.
- **LibreOffice,** if you have it in `/Applications`, is started by Condu to
  convert a spreadsheet, a presentation or a PDF into Word: on a copy of the
  file in that temporary folder, with a settings folder of its own, so it uses
  none of your LibreOffice settings. LibreOffice is another program with its
  own privacy rules (see "What goes online"). If it is not installed the tab says so and has a chip
  that opens libreoffice.org's download page in your browser; Condu itself
  asks nothing.
- macOS may ask once whether Condu may use your Desktop, Documents or
  Downloads folder (or iCloud Drive or another drive) when a result is put
  next to an original there. Say no and the tab offers another folder.

### Notifications

- **Off by default.** The tab asks "Show your Mac's notifications here?" and
  nothing is read until you press "Switch on" (`system = true` under
  `[notifications]`). It then needs **Full Disk Access**, which only you can
  give, in System Settings. That permission is much broader than this one
  tab: it lets an app read files macOS otherwise guards. Condu uses it for
  one file, the one in which macOS keeps Notification Centre, and for
  nothing else.
- **Read only.** That file is opened for reading and never written to.
  Closing a notification in the tab, or "Clear all", takes it off Condu's
  list; Notification Centre itself is not changed.
- **What is read:** for the newest 200 notifications, which app sent it, its
  title, subtitle and text, and when it came. They are shown in the tab, the
  newest one is shown once as a popup in the island (unless you muted that
  app, or switched "New notifications" off under **Settings, Popups**), and
  the closed island shows how many are unread.
- **What is kept:** the list is in memory only. To disk goes only which of
  the centre's you closed in the tab (`notices-closed.json`): for each, the
  centre's number and when it came, so that it stays closed after Condu
  starts again. Its app, title and words are not written. A number is
  forgotten once the centre no longer holds that notification. Nothing of a
  notification goes into the debug output or into what the tests can read
  (those get counts only). The other thing kept is the list of apps you
  muted, in `config.toml`.
- The file is read again when macOS changes it and when you open the tab.
- Condu's own reminders, event notes and ended timers are listed in the same
  tab under "Condu", whether or not the rest is switched on. They are not
  kept either.
- Switch it off again with **Settings, Notifications, Show the Mac's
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
- **Ending an app** happens only when you press its × and then "End". Condu
  asks the app to quit the way its own Quit does, so the app can still ask
  you to save. Only if it is still running three seconds later "Force end" is
  offered, and forcing takes one more click. Only your own apps that sit in
  the Dock can be ended; never Finder, the Dock, the login window or Condu
  itself, and nothing of the system or of another user.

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
  gives them to an app only with the Location permission. Condu makes macOS
  ask for it only when you press "Allow…" in the Wi-Fi list or in
  Settings. Condu never asks macOS where you are, and the names are neither
  kept nor sent. Without the
  permission Condu still knows whether a network is joined, not which.
- **Bluetooth** is not touched until you open the Bluetooth list for the
  first time; macOS asks you then, and only then: if it has forgotten your
  answer, Condu waits until you open the list again. After that Condu reads the names and
  addresses of your paired devices and whether each is connected, while the
  tab is open and for the "device connected" popup. Only the fact that you
  opened the list is kept (`controls.json`).
- **Until then, for that popup,** Condu looks at macOS' list of connected
  keyboards, mice and the like and at the sound devices, which need no
  permission, only to see whether one that is connected over Bluetooth came or
  went. It tells them apart by the number macOS lists for them, which is held
  in memory only; their names are not read for this. Nothing is looked at with both
  Bluetooth popups switched off.
- **What Condu changes, and only when you press it:** the volume and mute,
  the output in use, the microphone's mute, Wi-Fi on or off, a Bluetooth
  device connected or disconnected, light or dark. Each is done with the
  public call macOS has for it; dark mode goes through System Events, for
  which macOS asks you once (Automation). Night Shift, Focus, the brightness
  and Bluetooth itself are not changed by Condu at all: their tiles open
  System Settings.

### The volume keys and Caps Lock

- To answer the volume keys in place of macOS, and to notice Caps Lock,
  Condu needs the **Accessibility** permission. Condu never asks for it and
  macOS does not offer it: you add Condu yourself in System Settings. Without
  it Condu sees no key pressed outside its own fields, apart from its own
  ⌥Space and ⌃⇧4.
- With it, macOS hands Condu two kinds of events and no others: the top-row
  media keys, and the moment a modifier key (Shift, Control, Option, Command,
  Caps Lock) goes down or up. Of the first Condu acts on volume up, volume
  down and mute and passes every other one on untouched; of the second it
  looks at Caps Lock only. **The letters, digits and everything else you type
  are never handed to Condu,** and nothing about any key is kept or sent.
- This is active only while a popup that needs it is switched on: the volume
  popup together with "Show it instead of the Mac's own volume popup", or the
  Caps Lock popup. Switch both off under **Settings, Popups** and Condu
  listens to no key even with the permission.

### What the app looks at

- The measurements of your screens (is there a notch, how tall is the menu
  bar).
- **Where the menu bar's menus and icons are,** when the app in front or the
  Space changes: the closed island leaves them free. Only their place and
  size is read, never a name or what a menu holds, and nothing is kept. The
  menus of the app in front are read only with the Accessibility permission.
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
  changes, when the Mac wakes); if it is in a folder macOS guards (Desktop, Documents, Downloads,
  iCloud Drive, another drive), macOS asks you first. The Wallpapers tab
  reads your own wallpaper only to draw its card, and not at all when it is in
  one of those folders.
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
| Paste a calendar's link | the link's own host | once to check it; then at every start, every 30 minutes, when the Mac's time zone changes, and when the Calendar tab is opened after 5 minutes or more; one that has not answered since the start, a minute later, up to five times | a request for that link |
| Type a place for the weather | [Open-Meteo](https://open-meteo.com): `geocoding-api.open-meteo.com`, `api.open-meteo.com` | the name once per run of Condu; the weather when the Widgets tab is opened, at most every 30 minutes (after a failure, again after 20 seconds) | the place's name; then its position, rounded to two decimals |
| Open the Wallpapers tab on a section | [Wallhaven](https://wallhaven.cc) (`wallhaven.cc`, `th.wallhaven.cc`, `w.wallhaven.cc`) for Calm, Anime, Ghibli, Nature, Space, City and Minimal; [Bing](https://www.bing.com) (`www.bing.com`) for Today; [Picsum](https://picsum.photos) (`picsum.photos`, which passes on to `fastly.picsum.photos`) for Photos | the day's list once a day (Today's can be asked again after two hours), the small cards that are not on disk yet, and a full picture when you click one | the section's fixed search words (never anything you typed), the day's page number, and your screen's size and shape |
| Switch "a new wallpaper every day" on | the service of the chosen section | looked at when Condu starts, every hour, when the day changes and, if something is still missing then, when you change Spaces (after a failure, 20 seconds later at the earliest; never while an app is in full screen); the day's picture is fetched once, and once more when a larger screen is connected | the same |
| Switch "Synced lyrics" on (**Settings, Music**; off by default) | [LRCLIB](https://lrclib.net) (`lrclib.net`) | when the Music tab is opened while Music or Spotify has a song, and when another song starts while it is open; answers for the last songs stay in memory; a song nothing was found for is asked about again when the tab is opened | the song's title, artist, album and length |
| Allow Condu to ask Spotify, with the Music tab switched on | Spotify's own picture hosts: `i.scdn.co`, or another name ending in `.scdn.co` or `.spotifycdn.com` | once each time another song from Spotify shows, whether the tab is open or not: the closed island shows the cover too; one that didn't come is asked for again when the tab is opened | a request for the cover's picture, at the address Spotify itself gave |
| Switch "Look for updates" on (**Settings, General**; off by default), or press "Look now" there; both only once an update address is set (`[update] feed`) and the program has the makers' key, and today it has neither | the host of that address; after "Install and restart", the host the feed's file names for the package (that address is not part of what is signed; the package is tied to the feed by its size and hash) | with the switch on, a minute after each start and then once a day; with "Look now", at once; the package only when you press "Install and restart" | a plain request for the file: no number or name of your Mac, but, as in every request, the version of Condu that asks |

With `latitude` and `longitude` given under `[widgets]`, the name is not sent;
only the position is.

Nothing you typed goes to the picture services. With lyrics on, LRCLIB learns
which songs you had the Music tab open for; that is why it is off until you ask
for it.

Every request goes over https only, carries no cookie, no sign-in and no
referrer, and names the app (`User-Agent: Condu/0.1.0`) but not the languages
your Mac prefers, which macOS would otherwise tell every service. As with every
request on the internet, the service sees your internet address, and its own
privacy rules apply to what it does with that. How this is made sure of, and how
large an answer may be, is in [SECURITY.md](SECURITY.md#network).

A service may pass a request on to another address, as Picsum does (see the
table). Condu sends there no more than it sent to the first; what it follows
at all is in [SECURITY.md](SECURITY.md#network).

Four things open a page in your browser, only when you click them, and the
browser then connects as it always does:

| What you click | What opens | What that site gets |
|---|---|---|
| "Search the web for …", the last row in Search | `https://www.google.com/search?q=` and your words | the words you typed, and what a browser always sends |
| A tile in the AI tab | that assistant's site (or the app or site you added yourself) | a visit; nothing from Condu |
| "Open Google", "Open Outlook" or "Open Todoist" in "Your calendars" | that service's own settings page | a visit; nothing from Condu |
| "Get LibreOffice" in the Tools tab, shown only when LibreOffice is not installed | `https://www.libreoffice.org/download/` | a visit; nothing from Condu |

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
  calendars", clear **Place for the weather** under **Settings, Widgets**,
  switch "a new wallpaper every day" off, switch "Synced lyrics" off.
- Forget what Screen time counted with the bin in its tab; switch the Mac's
  notifications off under **Settings, Notifications**.
- Choose where screenshots go, whether they are also put on the clipboard and
  whether the camera sound plays under **Settings, Tools**. The screenshots and
  converted files are yours: delete them like any other file.
- Switch off the clipboard history, the file part of Search, or the Search
  key, each on its own (see above).
- Take back macOS permissions at any time under System Settings, Privacy &
  Security (Automation, Accessibility, Full Disk Access, Location Services,
  Bluetooth, Screen Recording). Condu works without any of them; only that feature then says
  what it is missing.
- Delete the data folder: `~/Library/Application Support/Condu/`. The app
  starts with empty settings the next time it opens.
- To remove the app completely, switch off "Start when I log in" if it is on,
  quit Condu, and delete `Condu.app` and the data folder. If you ever followed
  a calendar or kept private copies, also delete "Condu key for calendar links and private copies"
  (or "Condu clipboard key", its older name) in Keychain Access. If a wallpaper from Condu is on your desktop, put your own
  back first: the picture is a file in the data folder.

## Questions

Use the repository's issues. Put nothing private in an issue: anyone can read
it. For security vulnerabilities, see [SECURITY.md](SECURITY.md).
