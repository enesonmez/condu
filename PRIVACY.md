# Privacy

Last changed: 17 December 2026. Applies to Condu 0.1.0 (an unreleased
development version).

**In short:** Condu has no accounts, no ads and no tracking (telemetry).
Nothing about you reaches the people who make the app. Everything the app
keeps stays on your Mac, in a single folder. Condu asks nothing of the
internet until you ask it for something that lives there: a calendar you
follow by its link, the weather for a place you typed, wallpapers. Each
request goes straight to that service, carries no cookie and no account, and
says nothing about you or your files. The whole list is under "What goes
online" below.

Two things are worth reading closely. The clipboard history is on by default
and keeps what you copy in ordinary files. And a calendar's secret link is
the key to that calendar: Condu keeps it sealed and never shows or logs it.
Each has its own section below.

This page has two parts: what really happens today, and what will happen in
later phases. When a feature is added, its row moves from "Planned" to
"Today".

## Today

### What is kept on your Mac

| What | Where | For how long |
|---|---|---|
| Your settings | `config.toml` | until you delete it |
| The name of the tab that was last open | `state.json` | until you delete it |
| The notes you write (at most 100) | `notes.json` | until you delete them |
| The tasks you write (at most 300) | `todos.json` | until you delete them |
| The reminders you write (at most 200) | `reminders.json` | until a week after their time, or until you delete them |
| The last 10 things you opened from Search: for an app or a file its name and path, for a Settings page its name | `search.json` | until 10 newer ones push it out; one that no longer exists is dropped |
| Where the files you put on the shelf are (at most 60): paths only, never the files | `shelf.json` | until you take it off the shelf, or the file is gone |
| What you copied: text, links, the paths of copied files | `clipboard.json` | until newer copies push it out (200 entries at first), or you delete it; pinned entries stay |
| Pictures you copied, as PNG | `clipboard/` | as above, and at most 200 MB at first |
| The timer: what it was set to and when it ends | `timer.json` | until you delete it |
| The calendars you follow (at most 8): each one's name, colour and link; the link is sealed | `calendars.json` | until you remove the calendar from the list |
| The place you typed for the weather | `config.toml` (`place` under `[widgets]`) | until you clear it in Settings or in the file |
| Each wallpaper section's list of pictures for the day: the pictures' names at their service and their titles | `wallpapers/list-<section>.json` | until the next day's list replaces it |
| The small cards of the pictures listed | `wallpapers/small/` | until no section lists that picture any more |
| The pictures Condu put on your desktop, cut to your screen's size, as JPEG | `wallpapers/` | the 12 newest stay, and whatever a screen shows is never deleted; older ones are removed |
| Where your own wallpaper's file is and how it was fitted to the screen, for each screen; the name of the last picture put up by "a new wallpaper every day" | `wallpapers/kept.json` | until you delete it |

All of it is in the `~/Library/Application Support/Condu/` folder, in plain
files (JSON, TOML, PNG, JPEG); they are not encrypted, with the two exceptions
named below (a calendar's link, and private clipboard copies if you keep
them). Nothing else is kept. The app writes no log file.

Not kept at all: the events of the calendars you follow (they are held in
memory, from 62 days back to 400 days ahead, and fetched again at the next
start), the weather, and where your place is. Your own wallpaper's file is
never copied, moved or changed; only its path is remembered.

### The calendars you follow

- **The link is a secret.** Whoever has it can read that calendar. Condu takes
  it from the clipboard when you press **Paste link**, seals it with AES-GCM
  before it is written, and keeps it in `calendars.json`. The key is in your
  login Keychain, under the name "Condu clipboard key" (the same key seals
  private clipboard copies); it is made the first time something is sealed.
  The link is not shown on screen after it was pasted and is never written to
  the debug output.
- **Read only.** Condu asks for the calendar file and reads it. It never
  writes to a calendar and has no way to.
- **What leaves your Mac:** a request for that link, to the link's own host
  (Google, Outlook, Todoist, or wherever it points): once when you paste it,
  then at every start and every 30 minutes while Condu runs. A `webcal://`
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
  taken.
- **What it leaves alone:** a copy that a password manager marks as private
  (the `org.nspasteboard` "concealed" marker, and 1Password's own) is not kept
  at all. A copy an app marks as passing or machine-made ("transient",
  "auto-generated") is never kept.
- **Keeping private copies is your choice.** With **Keep copies from password
  managers too** on (`keep_private`, off at first) such text is sealed with
  AES-GCM before it is written, shown as dots in the list and never searched.
  The key is kept in your login Keychain as "Condu clipboard key", so another
  account or another Mac cannot read what was sealed. Until something has to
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

### What the app looks at

- The measurements of your screens (is there a notch, how tall is the menu
  bar).
- The size of the windows on screen: the island hides while an app is full
  screen. Window names and contents are not read.
- Whether the pointer is over the island; whether somewhere else was clicked
  while the island is open.
- Your Mac's language and accent colour.
- **In Search:** the names of the apps in the Applications folders, and, for
  what you type, the names and places of files in your home folder, asked from
  the Mac's own index (Spotlight's). Nothing inside a file is read, and your
  Library, hidden files and the insides of apps are left out. `files = false`
  under `[search]` switches the file part off. What you type is not kept;
  only what you open from the list is (see the table above).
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
  colour; if it is in a folder macOS guards (Desktop, Documents, Downloads,
  iCloud Drive, another drive), macOS asks you first. The Wallpapers tab
  reads your own wallpaper only to draw its card, and not at all when it is in
  one of those folders.
- **The size of your largest screen in pixels:** pictures are cut to it.
- **⌥Space:** macOS tells Condu when that one combination is pressed. Condu
  sees no other key and listens to no typing outside its own fields.

Apart from what the table above lists, none of this is recorded, and none of
it is sent anywhere.

### What goes online

Nothing, until you do one of the things in the first column. This is every
request today's Condu can make:

| What you do | Who is asked | When | What it gets |
|---|---|---|---|
| Paste a calendar's link | the link's own host | once to check it; then at every start and every 30 minutes | a request for that link |
| Type a place for the weather | [Open-Meteo](https://open-meteo.com): `geocoding-api.open-meteo.com`, `api.open-meteo.com` | the name once per run of Condu; the weather when the Widgets tab is opened, at most every 30 minutes (after a failure, again after 20 seconds) | the place's name; then its position, rounded to two decimals |
| Open the Wallpapers tab on a section | [Wallhaven](https://wallhaven.cc) (`wallhaven.cc`, `th.wallhaven.cc`, `w.wallhaven.cc`) for Calm, Anime, Ghibli, Nature, Space, City and Minimal; [Bing](https://www.bing.com) (`www.bing.com`) for Today; [Picsum](https://picsum.photos) (`picsum.photos`) for Photos | the day's list once a day (Today's can be asked again after two hours), the small cards that are not on disk yet, and a full picture when you click one | the section's fixed search words (never anything you typed), the day's page number, and your screen's size and shape |
| Switch "a new wallpaper every day" on | the service of the chosen section | looked at when Condu starts, every hour and when the day changes; the day's picture is fetched once | the same |

With `latitude` and `longitude` given under `[widgets]`, the name is not sent;
only the position is.

How these requests are made:

- Over https only. A redirect is followed only to another https address.
- No cookies are taken or sent, nothing is cached on disk, no sign-in is
  stored, and a name and password are never given, whoever asks.
- A request names the app, `User-Agent: Condu/0.1.0`, and says
  `Accept-Language: en` instead of the list of languages your Mac prefers,
  which macOS would otherwise put on every request an app makes. No referrer
  is sent.
- An answer larger than expected is refused: 10 MB for a calendar, 40 MB for
  a picture, 4 MB for a small card, 8 MB for a list.
- As with every request on the internet, the service sees your internet
  address, and its own privacy rules apply to what it does with that.

Three things open a page in your browser, only when you click them, and the
browser then connects as it always does:

| What you click | What opens | What that site gets |
|---|---|---|
| "Search the web for …", the last row in Search | `https://www.google.com/search?q=` and your words | the words you typed, and what a browser always sends |
| A tile in the AI tab | that assistant's site (or the app or site you added yourself) | a visit; nothing from Condu |
| "Open Google", "Open Outlook" or "Open Todoist" in "Your calendars" | that service's own settings page | a visit; nothing from Condu |

## Planned

None of the following exists yet. Each comes with its own tab; if you switch
the tab off, that data is not collected either.

### What will be kept on your Mac

| What | What for | Policy |
|---|---|---|
| Your notifications (if you give Full Disk Access) | showing them in the island | Notification Centre is only read; nothing is written to it. "Dismiss" removes the notification from the island only. |
| Which app is in front | screen time | Only the app's name and the minutes; no window title, address or content. At most 14 days. |
| The names of nearby Wi-Fi networks (if you give the Location permission) | showing the list of networks | Not recorded. |
| What is playing in Music or Spotify | the Music tab | Not recorded. |
| The screenshots you take | showing and using them | Until you delete them. |

### What will go online

| Service | When | What it gets |
|---|---|---|
| [LRCLIB](https://lrclib.net) (`lrclib.net`) | while music plays, if "Synced lyrics" is on (off by default). The code that asks is in the app already, but nothing calls it until the Music tab exists | the song's title, artist, album and length |
| The update address | only once the project has a release address and while "Look for updates" is on (off by default) | a request for the newest version |

These requests will be made the same way as today's: no cookies, no cache,
https only.

## What you can do

- Switch off any tab under **Settings, Tabs**. A tab that is off does nothing:
  with the Clipboard tab off the clipboard is not watched, with the Search
  tab off ⌥Space is not registered, with the Calendar tab off no calendar is
  fetched, with the Widgets tab off no weather is asked for, and with the
  Wallpapers tab off no picture is fetched or put up.
- Stop any of the requests on its own: remove a calendar from "Your
  calendars", clear **Place for the weather** under **Settings, Widgets**,
  switch "a new wallpaper every day" off.
- Switch off the clipboard history, the file part of Search, or the Search
  key, each on its own (see above).
- Take back macOS permissions at any time under System Settings, Privacy &
  Security. Condu works without permissions too; only that feature is greyed
  out.
- Delete the data folder: `~/Library/Application Support/Condu/`. The app
  starts with empty settings the next time it opens.
- To remove the app completely, switch off "Start when I log in" if it is on,
  quit Condu, and delete `Condu.app` and the data folder. If you ever followed
  a calendar or kept private copies, also delete "Condu clipboard key" in
  Keychain Access. If a wallpaper from Condu is on your desktop, put your own
  back first: the picture is a file in the data folder.

## Questions

Use the repository's issues. Put nothing private in an issue: anyone can read
it. For security vulnerabilities, see [SECURITY.md](SECURITY.md).
