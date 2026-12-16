# Privacy

Last changed: 16 December 2026. Applies to Condu 0.1.0 (an unreleased
development version).

**In short:** Condu has no accounts, no ads and no tracking (telemetry).
Nothing about you reaches the people who make the app. Everything the app
keeps stays on your Mac, in a single folder. Today's version never connects to
the internet itself; two buttons open a page in your browser.

The one thing worth reading closely is the clipboard history: it is on by
default and keeps what you copy in ordinary files. It has its own section
below.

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

All of it is in the `~/Library/Application Support/Condu/` folder, in plain
files (JSON, TOML, PNG); they are not encrypted, with the one exception named
below. Nothing else is kept. The app writes no log file.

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
  account or another Mac cannot read what was sealed. Until you switch this on
  and such a copy is made, Condu puts nothing into your Keychain.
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
- **The clipboard,** as described above.
- **⌥Space:** macOS tells Condu when that one combination is pressed. Condu
  sees no other key and listens to no typing outside its own fields.

Apart from what the table above lists, none of this is recorded, and none of
it is sent anywhere.

### What goes online

Nothing from Condu itself. There is no network call in the code. Two things
open a page in your browser, only when you click them, and the browser then
connects as it always does:

| What you click | What opens | What that site gets |
|---|---|---|
| "Search the web for …", the last row in Search | `https://www.google.com/search?q=` and your words | the words you typed, and what a browser always sends |
| A tile in the AI tab | that assistant's site (or the app or site you added yourself) | a visit; nothing from Condu |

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
| The secret links of the calendars you follow | showing events | Always encrypted; the link is not written to logs and not shown on screen. |
| The screenshots you take, the wallpapers you pick | showing and using them | Until you delete them. |

The calendar links will be sealed the way private clipboard copies are today:
CryptoKit AES-GCM, with the key in your login Keychain.

### What will go online

| Service | When | What it gets |
|---|---|---|
| [Open-Meteo](https://open-meteo.com) | in the Widgets tab, after you type a place name | that place name |
| [Wallhaven](https://wallhaven.cc), [Picsum](https://picsum.photos), [Bing](https://www.bing.com) | in the Wallpapers tab; once a day if "Daily" is on | the section you are looking at |
| [LRCLIB](https://lrclib.net) | while music plays, if "Synced lyrics" is on (off by default) | the song's title and artist |
| Your calendar's service | after you paste its link into Settings, at set intervals | a request for that calendar, made with its link |
| The update address | only once the project has a release address and while "Look for updates" is on (off by default) | a request for the newest version |

The requests will keep no cookies and will not use the system's web cache. As
with every website, these services see your internet address, and their own
privacy rules apply.

## What you can do

- Switch off any tab under **Settings, Tabs**. A tab that is off does nothing:
  with the Clipboard tab off the clipboard is not watched, and with the Search
  tab off ⌥Space is not registered.
- Switch off the clipboard history, the file part of Search, or the Search
  key, each on its own (see above).
- Take back macOS permissions at any time under System Settings, Privacy &
  Security. Condu works without permissions too; only that feature is greyed
  out.
- Delete the data folder: `~/Library/Application Support/Condu/`. The app
  starts with empty settings the next time it opens.
- To remove the app completely, switch off "Start when I log in" if it is on,
  quit Condu, and delete `Condu.app` and the data folder. If you ever kept
  private copies, also delete "Condu clipboard key" in Keychain Access.

## Questions

Use the repository's issues. Put nothing private in an issue: anyone can read
it. For security vulnerabilities, see [SECURITY.md](SECURITY.md).
