# Privacy

Last changed: 16 December 2026. Applies to Condu 0.1.0 (an unreleased
development version).

**In short:** Condu has no accounts, no ads and no tracking (telemetry).
Nothing about you reaches the people who make the app. Everything the app
keeps stays on your Mac, in a single folder. Today's version never connects to
the internet.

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

All of it is in the `~/Library/Application Support/Condu/` folder, in plain
text (JSON, TOML) files; they are not encrypted. Nothing else is kept. The app
writes no log file.

The Notes, Todo and Calendar tabs are part of Phase 2; the phase is not closed
yet.

### What the app looks at

- The measurements of your screens (is there a notch, how tall is the menu
  bar).
- The size of the windows on screen: the island hides while an app is full
  screen. Window names and contents are not read.
- Whether the pointer is over the island; whether somewhere else was clicked
  while the island is open.
- Your Mac's language and accent colour.

None of this is recorded or sent anywhere.

### What goes online

Nothing. There is no network call in the code.

## Planned

None of the following exists yet. Each comes with its own tab; if you switch
the tab off, that data is not collected either.

### What will be kept on your Mac

| What | What for | Policy |
|---|---|---|
| What you copy | clipboard history | At most 200 items (adjustable), with a size limit for pictures. Copies that password managers mark as "concealed" are not taken at all by default; if you switch that on, they are kept encrypted. The history can be switched off with one setting. |
| Your notifications (if you give Full Disk Access) | showing them in the island | Notification Centre is only read; nothing is written to it. "Dismiss" removes the notification from the island only. |
| Which app is in front | screen time | Only the app's name and the minutes; no window title, address or content. At most 14 days. |
| The names of nearby Wi-Fi networks (if you give the Location permission) | showing the list of networks | Not recorded. |
| What is playing in Music or Spotify | the Music tab | Not recorded. |
| The secret links of the calendars you follow | showing events | Always encrypted; the link is not written to logs and not shown on screen. |
| The files you put on the shelf | dragging them out again | Only the file's path is kept, not the file itself. |
| What you last opened from Search | suggesting it again | The last 10 items. |
| The screenshots you take, the wallpapers you pick | showing and using them | Until you delete them. |

Encryption will be done with CryptoKit AES-GCM; the key will be kept in your
login Keychain, so another account or another Mac cannot read this data.

### What will go online

| Service | When | What it gets |
|---|---|---|
| [Open-Meteo](https://open-meteo.com) | in the Widgets tab, after you type a place name | that place name |
| [Wallhaven](https://wallhaven.cc), [Picsum](https://picsum.photos), [Bing](https://www.bing.com) | in the Wallpapers tab; once a day if "Daily" is on | the section you are looking at |
| [LRCLIB](https://lrclib.net) | while music plays, if "Synced lyrics" is on (off by default) | the song's title and artist |
| Your calendar's service | after you paste its link into Settings, at set intervals | a request for that calendar, made with its link |
| Web search | only when you choose "Search the web for …", in your browser | the words you typed |
| The update address | only once the project has a release address and while "Look for updates" is on (off by default) | a request for the newest version |

The requests will keep no cookies and will not use the system's web cache. As
with every website, these services see your internet address, and their own
privacy rules apply.

## What you can do

- Switch off any tab under **Settings, Tabs**.
- Take back macOS permissions at any time under System Settings, Privacy &
  Security. Condu works without permissions too; only that feature is greyed
  out.
- Delete the data folder: `~/Library/Application Support/Condu/`. The app
  starts with empty settings the next time it opens.
- To remove the app completely, switch off "Start when I log in" if it is on,
  quit Condu, and delete `Condu.app` and the data folder.

## Questions

Use the repository's issues. Put nothing private in an issue: anyone can read
it. For security vulnerabilities, see [SECURITY.md](SECURITY.md).
