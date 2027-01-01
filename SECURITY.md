# Security

Condu's security model in one sentence: **the app cannot touch system files or
other apps' data; if it tried, three separate layers would catch it.** This
page describes that model as it is in the code today.

## What Condu never does

- It does not ask for an administrator password. It uses no `sudo`, no
  privileged helper (`SMJobBless`), no system extension, no kernel extension
  and no LaunchDaemon.
- It uses no private frameworks; it does not reach anything undocumented
  through `dlopen`, `dlsym` or `NSClassFromString`.
- It does not write to other apps' settings (no `defaults write`, no
  `CFPreferencesSet…`). The settings of the Mac it does change are few, each
  through the public call macOS has for it and each only when the user
  presses the control for it: the desktop picture, the volume and mute, the
  sound output in use, the microphone's mute, Wi-Fi on or off, a Bluetooth
  device's connection, light or dark, and whether Condu starts at login (see
  "What the app changes outside its own folder today"). For everything else it
  only opens the page of System Settings in question.
- It starts a program in three cases only, each after a click or key of the
  user and all through one file, `Sources/ConduKit/System/Run.swift`, with a
  list that is written in that file: macOS' own `/usr/sbin/screencapture` for
  a screenshot, LibreOffice's `soffice` to convert a spreadsheet, a
  presentation or a PDF into Word if the user installed LibreOffice in `/Applications`, and
  macOS' own `/usr/bin/ditto` to unpack an update (see "Updates"). There is
  no `osascript`, no shell and no other program; at launch and at rest it
  starts none. See "How Condu starts a
  program and writes for the user".
- It never brings up a macOS permission question on its own, and no feature
  stops working for the rest of the app when a permission is missing (see
  "macOS permissions").
- It does not write to `/System`, `/Library`, `/usr`, `/bin`, `/sbin`, `/etc`,
  `/var`, `/opt`, `/Applications`, or to any part of the user's `~/Library`
  that is not its own. The one exception is its own app, wherever that lies,
  while it installs an update.
- It does not change or hide the macOS Dock. It does not move, hide or close
  other apps' windows. It ends another app only from the Task Manager, only
  one of the user's own apps, and only after the user said so twice (see
  "Ending an app").
- It does not write a log to a file of its own. Debug output goes to stderr,
  only when the `CONDU_LOG` environment variable is set, and carries nothing
  that belongs to the user (clipboard text, titles, network names, a
  calendar's link or any other address that was asked, a notification's
  words, a song, an app's name).
- It does not update itself without a click, and takes no update that isn't
  signed with the makers' key (see "Updates").

## Why not the App Sandbox

With the App Sandbox on, macOS would give this guarantee. It cannot be used:
asking Music/Spotify with Apple Events, reading Notification Centre and
catching the volume keys are not possible inside the sandbox. The three layers
below stand in its place. The decision and the options that were weighed:
[docs/adr/0004-sandbox-yerine-filegate.md](docs/adr/0004-sandbox-yerine-filegate.md)
(in Turkish).

## Layer 1: `FileGate`, the only way to write

Every write, folder creation, move, copy and delete in the app goes through
`Sources/ConduCore/FileGate.swift`. The gate judges a path after following its
links (symlinks) and resolving its `..` parts; so a link that leads out of the
data folder does not open the gate.

**Always accepted**

| Place | What for |
|---|---|
| The data folder: `~/Library/Application Support/Condu/` (or the one given with `--data-dir`) and below | settings, the tabs' data (notes, tasks, reminders, search history, shelf, clipboard history and its pictures, timer, the followed calendars, the wallpapers' lists, cards and pictures) |
| The temporary folder: `$TMPDIR/dev.condu.mac/` and below | intermediate files, and the work folders in which every converted file and screenshot is first made (`workFolder()`) |
| Exactly `~/Library/LaunchAgents/dev.condu.mac.plist` | "start at login" on macOS 12 |

**Only while an update is put in place:** the app's own bundle and, next to it,
`<bundle>.new`. The permission is given in one function,
`Updater.put` (`grantOwnBundle`), and taken back when it ends, however it ends.

**Always refused** (even if the user picked it)

- `/` and the home folder itself
- `/System`, `/Library`, `/usr`, `/bin`, `/sbin`, `/etc`, `/var`,
  `/private/etc`, `/private/var`, `/opt`, `/cores`, `/dev`, `/Applications`,
  `/Network`, `/Volumes/Recovery` and everything below them
- everything under `~/Library` (apart from the two exceptions above): that is
  where other apps keep their settings and data

The user's own temporary folder lies under `/private/var` but is not the
system's: a result may be put there if the user picked it.

**Accepted if the user picked it:** a folder for a result. This
is `deliver(_:to:base:ext:create:)`, and it is the only way something Condu
made reaches a folder outside its own: the folder of a file the user gave to
convert, a folder the user chose with "Choose a folder…", or the screenshots
folder of the settings (`~/Pictures/Screenshots` at first; with `--data-dir`
a folder inside the data folder). The refusal list above applies here too
(`canDeliver`).

More rules:

- `deliver` moves a result (a file or a folder) out of a work folder into the
  user's folder under a name nothing has yet ("report.pdf", "report 2.pdf"…).
  The check that the name is free and the move are one step of the system's
  (`renamex_np` with `RENAME_EXCL`; to another disk a copy with
  `COPYFILE_EXCL`, or a folder made with `mkdir` that fails if it is there),
  so a file another program makes in the meantime is never replaced. A name
  cannot hold a `/`, a `:` or a `\`, cannot start with a dot (a hidden file)
  and is cut at 200 characters. Only something inside Condu's data folder or
  temporary folder is handed over, never something of the user's. The folder
  is made only if the caller said so (the screenshots folder), and never over
  a file.
- Work folders are removed by whoever asked for them when the work ends;
  one that a quit left behind is removed (`sweepWork()`) when the Tools tab
  starts, if it is more than a day old.
- Writes are atomic: the file is first written somewhere else (macOS picks
  where), then moved into its place.
- For a copy only the destination is checked; the source is only read.
- `freeName` finds a name nothing has yet inside Condu's own folders.
- `writePrivate` writes like `write` and then makes the file readable by the
  user only (mode `0600`). Its one use is the sealing key of a data folder
  given with `--data-dir` (see "Secret data").
- `--data-dir` does not accept just anywhere: system folders, anything under
  `/private` (apart from subfolders of the temporary folders), the home folder
  itself and any other place under `~/Library` cannot be the data folder. If
  the app is started with such a path, it says so and quits.

All of this is tested in `Tests/ConduCoreTests/FileGateTests.swift`.

## Layer 2: `scripts/check-forbidden.sh`, the source and binary scan

Every time `make gates` runs, the source code and the built binary are scanned
for the ways an app could get around the rules; if one is found, the gate
fails. The exact patterns are in the script; they are about:

| What is looked for | Where it is allowed |
|---|---|
| Asking for an administrator, installing something for the whole Mac | nowhere |
| Private frameworks and ways to reach them (`dlopen`, `NSClassFromString`…) | nowhere |
| Changing another app's settings | nowhere |
| Writing, moving or deleting a file, low-level calls included | `Sources/ConduCore/FileGate.swift` |
| Handing a framework a place to write to itself (`AVAssetWriter`, `.outputURL =`…) | `Sources/ConduKit/System/Convert.swift`, which gives it a work folder of the gate's |
| Starting a process | `Sources/ConduKit/System/Run.swift`, which starts only what its `RunTool` list names |
| Asking the internet | `Sources/ConduKit/System/Net.swift` |
| SwiftUI; a dependency named in `Package.swift` | nowhere |
| In the built binary: names of private frameworks or administrator calls, a path of the Mac it was built on; in its signature: entitlements that would weaken it | nowhere |

A line that ends in `// allowed: <reason>` is skipped; there are two, and both
remove the tests' own socket, which the packaged app does not have. A file is left
out by its name alone: a line elsewhere that names it in a
comment is still found. The gates refuse to judge an app built before the
source last changed (`scripts/check-size.sh`). `make package` puts the very app it
packs through the same gates.

On top of this, `scripts/check-compat.sh` checks that the binary links only to
libraries under `/System/Library/Frameworks/` and `/usr/lib/`: there is no
library embedded in the bundle or installed afterwards.

## Layer 3: the write fence test

`aDayInEveryTabWritesNothingOutsideTheFence` (`Tests/E2ETests/FenceE2E.swift`)
runs the built app under macOS' `sandbox-exec`, with a profile that allows
everything except writing files. It opens every tab and every page of Settings,
types, copies, puts a file on the shelf, converts a picture, takes a (scripted)
screenshot, changes a setting and restarts. It may write only to:

| Place | Why |
|---|---|
| the test's own folder | the data folder, the socket and the folders for results |
| `dev.condu.mac` in the user's temporary folder | Condu's own temporary folder (Layer 1) |
| `TemporaryItems/NSIRD_Condu_…` in the user's temporary folder | macOS' Foundation makes the new file of an atomic write there, then moves it into its place |
| `dev.condu.mac` in the user's cache folder | macOS' Metal keeps the shaders it built for the app's drawing there |
| `/dev/dtracehelper` | every program tells DTrace about itself as it is loaded |

One more thing is let through that is no write: macOS asks whether an app's
folder *could* be written to, and the sandbox counts the question. A folder has
no data of its own, so this lets nothing in it be made, changed or removed.

**How a refusal is seen.** The first write outside the fence kills the app
(`SIGKILL`), also while it quits, and the test fails. A refusal that only made
the call fail could be swallowed by the app, and the system's log leaves some of
them out. A second test, `aWriteOutsideTheFenceEndsTheApp`, puts the same fence
around another folder and expects the app to be killed at its first write.

If `sandbox-exec` is missing or refuses to run (Apple has deprecated it), both
tests are reported as **skipped**, not as passed.

**What it does not prove.** Only what the test does is tried. Behind `--e2e` the
adapters onto macOS are scripted, so what the real ones cause is not seen: the
wallpaper, the Keychain, LibreOffice, the real `screencapture`, the launch agent
of macOS 12. Nor is what macOS' own services write when the app asks them
to (its preferences, for one).

## Signature and entitlements

- The app is signed with the hardened runtime on: with a certificate the
  person who builds it made for themselves (`make signing`), or ad hoc if there
  is none. Neither says anything to another Mac about who made the app.
- `make package` signs with a "Developer ID Application" certificate if the
  keychain holds one, and has Apple's notary check both packages; the first
  passed on 27 December 2026. The certificate, Apple's password and the key of
  the updates stay on the makers' Mac: the tests on GitHub sign nothing and are
  given no secret.
- `make signing` puts a key that is good for signing programs only into the
  login keychain of whoever runs it. It needs no administrator and changes no
  trust settings. Whoever gets hold of that key can sign a program that macOS
  takes for Condu on that Mac, permissions included: it belongs in no
  repository and no message.
- It has two entitlements. Each only lets macOS bring up its question, which
  the hardened runtime otherwise refuses in silence; the user still decides.
  - `com.apple.security.automation.apple-events`: for sending Apple Events to
    Music, Spotify and System Events (see "Apple Events"). macOS asks once for
    each of the three, before the first event goes out.
  - `com.apple.security.personal-information.location`: for the names of Wi-Fi
    networks.

  `scripts/check-compat.sh` stops the build if `Info.plist` has a sentence for
  a question the signature doesn't allow.
- `Info.plist` carries the sentences macOS shows in its own questions: for
  Apple Events, for Location (the names of Wi-Fi networks) and for
  Bluetooth.
- Signed ad hoc, every build is another app to macOS, and the permissions given
  to the last one are refused to the next. Signed with the same certificate
  they stay.

## What the app changes outside its own folder today

Two kinds of file are written outside the data folder, both through
`FileGate.deliver` (see "How Condu starts a program and writes for the
user"): a screenshot the user took, and a file the user had converted.
Besides them there are only Condu's temporary files, its own app, which an
update replaces, and on macOS 12 its launch agent, while it starts at
login (see "Layer 1"). These are the things Condu does beyond the data folder,
all with public APIs, all at user level, and each only when the user does what
the last column says:

| What | How | When |
|---|---|---|
| Puts something on the clipboard | `NSPasteboard` | a click on an entry of the Clipboard tab; Return on a sum in Search |
| Opens an app, a file, a folder, a System Settings page or a web address | `NSWorkspace.openApplication` for an app (macOS is not asked to pass on a right to write into it), `NSWorkspace.open` for the rest | a click or Return on a result or a tile |
| Shows a file in Finder | `NSWorkspace.activateFileViewerSelecting` | ⌘Return in Search; a click on a file on the shelf; the button for a converted file in the Tools tab; the one for the data folder in Settings |
| Ejects a drive | `NSWorkspace.unmountAndEjectDevice` | the eject button next to a drive that can be ejected; if macOS refuses, the island says the drive is in use |
| Hands files, text or a picture to another app | AppKit drag and drop | dragging an entry out of the shelf or the clipboard list, or a screenshot out of the Tools tab |
| Registers one key combination for itself | Carbon `RegisterEventHotKey` | at start, if the Search tab is switched on and `[search] hotkey` is not empty (⌥Space by default); a second one for the screenshot key, see below. While Condu runs, other apps that registered the same combination don't hear it |
| Plays the system sound "Glass" or "Ping" | `NSSound` | a timer ends ("Glass"); a reminder or the note before an event shows, with `[calendar] sound = true`, the default ("Ping") |
| Has macOS start Condu at login | `SMAppService.mainApp`; on macOS 12 a launch agent, written through `FileGate` | "Start when I log in" is switched on or off (off by default); while it is on, again at every start, so that macOS starts the copy in use |
| Adds one item to the login Keychain | `SecItemAdd` | the first time something is sealed: when a calendar is followed, or with `[clipboard] keep_private = true` when a private copy is kept (see "Secret data") |
| Changes the desktop picture, on every screen | `NSWorkspace.setDesktopImageURL` | a click on a card in the Wallpapers tab; once a day if the user switched "a new wallpaper every day" on, and then also on a screen connected later that still shows an older picture of Condu's (`[wallpapers] daily`, off by default) |
| Asks a service on the internet | `URLSession` (see "Network") | a calendar's link was pasted; a place was typed for the weather; the Wallpapers tab was opened, or "every day" is on; lyrics were switched on; a song with another cover shows while Spotify plays, once the user has allowed Condu to ask Spotify |
| Sets the volume and mute of the output in use | Core Audio (`AudioObjectSetPropertyData`: the device's main volume and mute) | the volume line or the mute button in Quick Controls is used; a volume key is pressed, if Condu was given Accessibility and `take_volume_keys` is on |
| Makes another sound output the one in use | Core Audio (the default output device) | a click on an output in Quick Controls |
| Mutes or unmutes the microphone | Core Audio (the default input device's mute) | the Microphone tile |
| Switches Wi-Fi on or off | CoreWLAN (`CWInterface.setPower`) | the switch at the top of the Wi-Fi list |
| Connects or disconnects a paired Bluetooth device | IOBluetooth (`openConnection`, `closeConnection`) | "Connect" or "Disconnect" beside a device in the Bluetooth list |
| Switches the Mac between light and dark | an Apple Event to System Events (see "Apple Events") | the Dark mode tile |
| Tells Music or Spotify to play, pause, skip, seek or set its own volume | an Apple Event to that player (see "Apple Events") | the buttons, the seek line and the volume line in the Music tab |
| Takes the volume and mute keys from macOS | a `CGEventTap` (see "The event tap") | at start and when the settings change, only if the user added Condu under Accessibility and `[popups] volume` and `take_volume_keys` are on |
| Asks an app to quit, or forces it | `NSRunningApplication.terminate()`, `forceTerminate()` (see "Ending an app") | "End", and after it "Force end", in the Task Manager |
| Starts macOS' screenshot tool and saves its picture | `screencapture` through `Run.swift`; the file through `FileGate.deliver` into `~/Pictures/Screenshots` (or `[screenshots] folder`) | **Area** or **Screen** in the Tools tab, or the screenshot key |
| Puts the screenshot on the clipboard | `NSPasteboard` | the same, with `[screenshots] copy = true` (the default), for a picture of at most 24 MB |
| Registers a second key combination for itself | Carbon `RegisterEventHotKey` | while the Tools tab is switched on and `[screenshots] hotkey` is not empty (⌃⇧4 by default) |
| Converts a file and saves the result next to it | macOS' own frameworks (ImageIO, AVFoundation, PDFKit, AppKit's document reader); the file through `FileGate.deliver` | a chip in the Tools tab, after files were dropped or chosen |
| Starts LibreOffice | `soffice` through `Run.swift`, on a copy of the file in Condu's work folder | a chip for a spreadsheet, a presentation or PDF into Word, only if LibreOffice is in `/Applications` |
| Replaces its own app and starts it again | `ditto` through `Run.swift` to unpack, then `FileGate` (see "Updates") | "Install and restart" in Settings or on the island, once an update was found |

About the desktop picture: it is changed with the one public call and nothing
else; no setting of macOS is written and no file of the system's wallpaper
store is touched. The picture put up is a file in Condu's own `wallpapers/`
folder. Before the first change Condu remembers, for every screen, the path of
the user's own picture and how it was fitted (`wallpapers/kept.json`); if
that cannot be written, nothing is changed. The user's file is never copied,
moved, changed or deleted, and "Yours" gives macOS that same path again. What
the public call cannot do: macOS changes only the Space in front, and for a
wallpaper that moves it names one file that stands for them all. That file is
never put up; Condu asks for a second click before it changes such a wallpaper,
and "Yours" opens System Settings.

About dragging out with "Move": Condu only offers the file and says that a
move is allowed. The app the file is dropped on (Finder, usually) does the
moving; Condu itself never moves, copies or deletes a file of the user's. The
shelf keeps paths, not files.

About the key: the hot key service tells Condu that its own combination was
pressed and nothing else. No other key is seen, no event tap is installed and
no permission is needed. If macOS refuses the registration (another app
holds the combination, or the setting is no combination), Condu's key does
nothing and the island says so once.

## How Condu reaches into macOS

The user allowed the changes in the table above; all are at user level and
done with public APIs. Four of the ways deserve their own description. What is
written here is what the code does; in the tests each stands behind an adapter
that is replaced by a scripted one, and which of them have been tried against
the real thing is in [docs/STATUS.md](docs/STATUS.md), "Not proven
yet".

### Apple Events

- Condu sends the plain Apple Events that an AppleScript would send, from inside
  the app (`System/Automation.swift`). No script is run, no process is started
  and `osascript` is not used.
- There are exactly three addressees: Apple's Music (`com.apple.Music`),
  Spotify (`com.spotify.client`) and System Events. The events are fixed in
  the code (`MacMusic` and `MacAppearance`); the only things put into them are a
  number of seconds for seeking, a volume from 0 to 100, and yes or no for dark
  mode. Nothing the user typed and nothing that came from the internet or from a
  player becomes part of one, but the song a player has just named, when that
  player is asked about it.
- **A player is never started.** Before any event Condu looks whether that
  player runs; one that does not is not addressed. (System Events is macOS'
  own helper without a window; Condu has macOS start it, in the background,
  when the Dark mode tile is pressed and it isn't running.)
- A player is asked only once the user has allowed it. Before every event
  Condu looks whether it may (`AEDeterminePermissionToAutomateTarget` without
  asking); macOS' question comes only from "Allow…" in the Music tab or in
  Settings, or one of the player's buttons. Until then only the notices the
  players send to every app are used. System Events is told to switch only when
  the Dark mode tile is pressed, and only once macOS has said
  yes: the question, which "Allow…" in Settings can bring up too, is waited for
  in the background.
- Every answer is waited for in the background, 2 seconds at most for the players
  and 3 for System Events, so an app that does not answer never holds the island up.
- macOS asks the user once per addressee (Automation). If the answer is no,
  macOS gives error -1743: the Music tab then shows what the notices say and
  how to allow the rest, the Dark mode tile says macOS did not let it, and
  what a button showed is taken back.
- What comes back from a player is treated as data: text is drawn, numbers
  are clamped, the cover is decoded as a picture. A cover's address from
  Spotify is fetched only if it is https and on one of Spotify's own picture
  hosts (see "Network").

### The event tap

- Installed only if macOS says the user gave Condu Accessibility for all apps
  (`Trust.full`). From macOS 27.3 on it can be given for some apps only; that is
  not enough, because the events of every app go through the tap. Condu never
  requests that permission and never brings up its question; it only looks: when it starts, when the Mac
  wakes, when the settings change, and every three seconds while a popup needs
  the tap and the permission isn't there. It also looks when the app in front,
  the Space or the screens change and, on macOS 27, when something in the menu bar
  moves, to see where menus and icons are, and while a page
  of Settings shows where the permission stands.
- Installed only while a popup needs it: `[popups] volume` together with
  `take_volume_keys` ("Show it instead of the Mac's own volume popup"), or
  `caps_lock`, and only the one of the two taps it needs. Otherwise there is no tap,
  with or without the permission. A Condu started with `--e2e` never installs one.
- **It never outlives the permission.** A tap that can take events is a gate in
  the way of everything the user does, and macOS goes on sending events through
  it after Accessibility was switched off, while it refuses what comes out: no
  click or key reaches any app. (Seen on macOS 26.3.1 on 20 December 2026; the
  Mac had to be restarted.) So while there is a tap the permission is looked up
  every second by a timer, which needs no event to run; without it the tap's
  port is invalidated, which macOS can't refuse. A tap macOS switched off is
  switched on again only with the permission. Caps Lock, which is never taken,
  comes through a tap of its own that only listens.
- The taps are given a mask of **two kinds of events and no others**. The one that
  can take events gets the system-defined ones, which the top-row media keys send;
  the one that listens gets the changes of the modifier flags (Shift, Control,
  Option, Command, Caps Lock). Ordinary key-down and key-up events are in neither
  mask: macOS never hands them a letter, a digit or anything typed.
- Of the media keys Condu acts on three (volume up, volume down, mute) and
  passes every other event on untouched. Of the modifier changes it looks at
  Caps Lock only.
- macOS sends a system-defined event with every mouse click too, and a mask can't
  leave those out. Condu passes them on.
- **macOS 27.3 lists all of this** in its indicator in the menu bar: an event passed
  on as control of the app it went to, the tap that listens as use of the keyboard
  and mouse, and a look at where an app's menus are as access to that app.
- A volume or mute key is taken away from macOS only if Condu itself then
  changes the level; an output without a level of its own is left to macOS.
  The key going up is treated like the key going down, so macOS never sees
  half a press.
- Nothing about any key is written anywhere. The brightness keys are left to
  macOS.

### Ending an app

- Only from the Task Manager, only for a row that is an app of the user's
  own with a place in the Dock (`activationPolicy == .regular`). Never Condu
  itself, Finder, the Dock, the login window or SystemUIServer; never a bare
  program; nothing of another user (those are not even listed).
- The × asks "End" or "Cancel". "End" calls
  `NSRunningApplication.terminate()`, which is what the app's own Quit does:
  the app can still ask to save, and can refuse.
- "Force end" (`forceTerminate()`) is offered only if the app is still there
  3 seconds later, and forcing needs that second click. Nothing is forced
  without it.
- No signal is sent, `kill` is not used, and there are no administrator
  rights, so Condu can end nothing the user could not quit themselves.

### Reading Notification Centre

- What is read of a notification, what is kept and how it is switched on is in
  [PRIVACY.md](docs/PRIVACY.md#notifications). Here is how the file is read.
- macOS keeps Notification Centre in an SQLite file
  (`~/Library/Group Containers/group.com.apple.usernoted/db2/db` on newer
  versions; under the user's own temporary folder on older ones). An app can
  read it only with Full Disk Access, which only the user can give.
- The file is opened with `SQLITE_OPEN_READONLY` and queried with one fixed
  `SELECT` for the newest records. Condu sends it no statement that
  writes: no record is deleted or marked, and the centre is not told
  anything. A test checks that a database it made itself is byte for byte the same after being read.
  macOS keeps this database in write-ahead mode, and with such a database
  SQLite's own reader uses the shared-memory file beside it (`-shm`) for its
  locks: seen with a made-up database, where the other two files stayed byte
  for byte the same. On a real Notification Centre, looked at in Finder, their
  times and sizes did not change while Condu read it.
- Condu also watches the file beside it (`-wal`) for changes, with a
  file-system event source that carries no data, and reads again 0.6 seconds
  after the last change.
- The file's layout is macOS' own and not documented. When a query does not
  fit, the adapter answers "unreadable" and the tab says so; it does not
  guess.
- This is the only use Condu makes of Full Disk Access. `FileGate` is not
  widened by it: the permission lets macOS allow reads, and every write
  still goes through the gate, which refuses all of `~/Library` but Condu's
  own folder.

### Left out, because there is no public way

Switching Bluetooth itself, Night Shift and Focus; reading or setting the
brightness; what plays in a browser; how busy the graphics processor is; a
Bluetooth device's battery; dismissing a notification in Notification Centre.
The tiles for Night Shift, Focus and the brightness open the page of System
Settings; Bluetooth's opens the list of devices. Joining a
Wi-Fi network is not offered either (it needs the network's password).
Touching the Dock is among the things that are not allowed, and is not done.

## macOS permissions

**All are optional, and none is asked for on the app's own initiative.** A
question from macOS appears only as the direct result of something the user
just did: what the table names, or "Allow…" in Settings, for one nobody
has answered yet. The Accessibility and Full Disk Access permissions are never
requested at all: the user adds Condu in System Settings. Without a
permission only that feature is affected; it shows what it can and says how
to allow the rest.

| Permission | Which feature | What brings up macOS' question | Without it |
|---|---|---|---|
| Automation: Music, Spotify | the place in the song, the cover, the player's volume, the buttons | pressing "Allow…" in the Music tab, or one of that player's buttons, while it runs | title, artist and album from the players' notices; the buttons change nothing |
| Automation: System Events | switching dark mode | pressing the Dark mode tile for the first time | the tile says macOS did not let it |
| Accessibility | taking the volume and mute keys; the Caps Lock popup; where the menus of the app in front are and, on macOS 27, where the icons begin and when they move, so the closed island leaves them free | nothing: never requested. **Settings, Popups** and **Permissions** have a button that opens the page | the level still shows when it changes, beside macOS' own popup; no Caps Lock popup; the closed island makes room for the menu bar's icons only |
| Full Disk Access | reading Notification Centre, read only | nothing: never requested. The tab, **Settings, Tabs, Notifications** and **Permissions** have a button that opens the page | the tab lists only Condu's own notices and says why |
| Location | the names of Wi-Fi networks (macOS counts these as location; no position is ever asked for) | pressing "Allow…" in the Wi-Fi list | the list says macOS does not tell the names; the Wi-Fi switch still works; the popup has no name in it |
| Bluetooth | the list of paired devices, connecting, disconnecting, the names in the popup | opening the Bluetooth list; IOBluetooth is not touched before that, nor while macOS would have to ask (`CBManager.authorization`) | the list says so and how to allow it; the popup has no name in it: it goes by the I/O Registry and Core Audio, read only (`Wireless.swift`) |
| Screen Recording | screenshots: macOS' tool shows other apps' windows only if the app that started it has this permission | pressing **Area** or **Screen**, or the screenshot key (`CGRequestScreenCaptureAccess`), and never opening the tab; where it stands is looked up before every picture (`CGPreflightScreenCaptureAccess`) and nothing about it is remembered | no picture is taken; the tile says how to allow it and has a button that opens the page; macOS needs a restart of Condu to count the permission |

Nothing else the tabs do (reading the clipboard, asking the Mac's index for
file names, the hot key, drag and drop, making the Keychain item, requests to the
internet, changing the desktop picture, measuring the Mac, being told which
app is in front, reading and setting the volume, reading the battery and
whether Wi-Fi is on and joined, seeing a Bluetooth keyboard or headset come
and go) brings up a prompt from macOS. One more prompt can come
from macOS on its own: with `theme = "wallpaper"` Condu reads the desktop's
picture, and if that file is in the Desktop, Documents or Downloads folder,
in iCloud Drive or on another drive, macOS asks the user whether Condu may
read that folder. If the answer is no, the theme has no colours to take and
nothing else is affected. The Wallpapers tab does not read a picture of the
user's that is in one of those places (`WallDesk.readsWithoutAsking`). The same
question may come, once, when a converted file is put next to an original in one
of them; if the answer is no, the tab offers another folder. The question about
Condu's own Keychain item comes only after a click (see "Secret data").

Whether a permission is there is asked of macOS each time, by calls that never
bring up a question, and not remembered: macOS ties it to the very build it was
given to, so after a rebuild or an update it may be gone, and a remembered
"yes" would bring up the question out of nowhere. The one thing kept is that
the Bluetooth list was used, `{"bluetooth": true}` in `controls.json`.

**Settings** shows below each setting whether the permission it needs is there,
and all of them on its Permissions page. Looking brings up no question. The
button does, for one nobody has answered yet ("Allow…"); for any other it opens
the page of System Settings. Full Disk Access is known only from reading
Notification Centre, so with the Mac's notifications switched off the page says
that it isn't used, and nothing is read to find out.

## What the app reads outside its own folder

What is read, when, and what of it is kept is listed in
[PRIVACY.md](docs/PRIVACY.md#today), feature by feature. Reading is never more than
that: nothing outside Condu's own folder is changed by it. The macOS call behind
each source is in [docs/TEKNIK-TASARIM.md](docs/TEKNIK-TASARIM.md), section 17
(in Turkish). Two things people ask about:

- The **size and layer** of the windows on screen and the app they belong to are
  read, to tell whether an app is full screen, where the menu bar's icons are and
  whether macOS' window for emoji is open; their names and contents are not, so
  this needs no Screen Recording permission.
- While the island is open Condu is told that somewhere else was clicked (to
  close the island), not on what. Where the pointer is then is looked at only to
  see whether it is over that window for emoji. Keystrokes are not listened to.

## How Condu starts a program and writes for the user

The decision and the alternatives: [docs/adr/0008-surec-baslatma-ve-sonuc-teslimi.md](docs/adr/0008-surec-baslatma-ve-sonuc-teslimi.md)
(in Turkish). What has been tried for real is in
[docs/STATUS.md](docs/STATUS.md).

### Starting a program (`Run.swift`)

- The list is the `RunTool` enum: `/usr/sbin/screencapture`,
  `/Applications/LibreOffice.app/Contents/MacOS/soffice` and `/usr/bin/ditto`.
  `ditto` is given only `-x -k`, the downloaded package and an empty folder,
  both in a work folder of Condu's own, and only after the package's hash was
  found to be the signed one. A caller names a
  case, never a path. A new program is a new case, in that one file.
- A program is started by its full path with its arguments as a list: there is
  no shell, so nothing in a file's name can become a command. It is started
  only if it is a real file at exactly that place (no link that leads
  elsewhere), runnable, not writable by group or others, and owned by root or
  the user. That keeps out the other users of the Mac, not the user's own
  programs: LibreOffice, where the user installed it, is the user's own file,
  and a program running as that user could put another in its place, which
  Condu would then start as its child. Nothing checks who signed it.
- It gets a small environment of its own (PATH, HOME, TMPDIR, USER, LOGNAME,
  LANG; nothing else of Condu's) and no input.
- It has a time limit: 300 seconds for macOS' picker, 20 for a whole screen,
  120 for LibreOffice and for `ditto`. When it is up, or when the user presses Cancel, the
  program is asked to end and, 2 seconds later, ended for good.
- It is never started on the main thread (it would make the island stand
  still); the call refuses and gives nil there.
- What it prints is kept to 64 KB and used for the log only; the arguments are
  never logged.
- All three run with the user's own rights. Nothing is started with more.

### Screenshots

- macOS' tool takes the picture; Condu never reads the screen: no call that
  returns the screen's pixels is made anywhere in the code. Condu gets a file
  and puts it where the user's folder setting says, through `deliver`.
- Screen Recording is the permission macOS wants for it, and no other feature
  uses it. Without it a picture would show only the desktop picture and Condu's
  own windows, so none is taken. When it is looked at and when macOS asks is in
  the table under "macOS permissions".
- The island leaves the screen first and the tool starts 0.4 seconds later, so the
  island is not in the picture; it is back when the tool is done.
- The screenshot key is registered with the same hot key service as ⌥Space (it
  sees no other key and needs no permission), only while the Tools tab is
  switched on. It is not registered with `--e2e`.
- The picture may go to the clipboard too (`[screenshots] copy`, on by
  default, at most 24 MB). Condu's own clipboard history then keeps that copy
  like any other copy, if the history is on; see [PRIVACY.md](docs/PRIVACY.md).

### The converter

- Condu reads the files it is given and **never writes to, moves or deletes the
  original.**
- Every result is made in a work folder of the gate's (`workFolder()`, under
  the temporary folder) and then handed over with `deliver` (see "Layer 1"):
  beside the original, or in the folder the user chose when that one can't be
  written to.
- Everything but spreadsheets and presentations is done by macOS' own
  frameworks inside the app, and nothing is asked of the internet. A film or a
  sound file is opened so that media it names elsewhere is never fetched, and
  HTML and web archives are never read at all (their reader could load things
  from the internet).
- Spreadsheets and presentations (and PDF into Word) are done by LibreOffice,
  only if it is installed. Condu runs it with `--headless`, on a **copy** of the
  file in a work folder, with a settings folder of its own in that work folder
  (so it reads and writes none of the user's LibreOffice settings), under a
  120-second limit. Whatever LibreOffice does inside, Condu takes only the
  result file it expected. LibreOffice is other people's program: Condu cannot
  vouch for it, and a file it is given is a file the user chose.
- The framework calls that write a file themselves (`AVAssetWriter`,
  `CGImageDestination…` and the like) are used only in `Convert.swift`, always
  into a work folder; the scan above looks for them elsewhere.

## Network

Who is asked, when, and what each one gets is the table "What goes online" in
[PRIVACY.md](docs/PRIVACY.md#what-goes-online). Nothing is asked until the user does
one of the things in its first column. Here is what keeps it that way. The app
never listens on a network port.

### One way out: `Net`

Every request goes through `Sources/ConduKit/System/Net.swift` (`URLNet`); the
rules it keeps are pure code in `Sources/ConduCore/NetRules.swift` and are
tested there. No tab uses `URLSession` itself, and there is no third-party
HTTP library.

- **https only.** An address with another scheme, without a host, or with a
  name or password in it is not asked (`NetRules.allowed`). A `webcal://`
  calendar link is asked over https.
- **A redirect is followed only to https** (`NetRules.mayRedirect`).
- **Nothing is carried between requests.** The session is ephemeral, with the
  cookie store, the cache and the credential store switched off: no cookie is
  taken or sent, nothing is cached on disk, no sign-in is kept.
- **No name or password is ever sent.** A server's request to sign in is
  cancelled; only the usual check of the server's certificate is done, by
  macOS.
- **Three headers are Condu's own:** `User-Agent: Condu/0.4.0`,
  `Accept-Language: en` and `Accept: */*`. The second is there so that the
  list of languages the Mac prefers, which `URLSession` would otherwise put
  on every request, does not go out. The end-to-end tests
  check that no cookie, no `Authorization` and no `Referer` goes out.
- **An answer larger than the caller's limit is refused:** before reading,
  when the server says how long it is; otherwise as soon as it grows past the
  limit, and what was read is thrown away. The limits: 10 MB for a calendar
  file, 40 MB for a full picture, 4 MB for a small card, 3 MB for a song's
  cover, 8 MB for JSON.
- **Only an answer with a 2xx status counts.** Anything else, 20 seconds
  without a byte, more than 120 seconds in all, or any error is "nothing" to
  the caller; `Net` itself never
  tries again.
- **Never on the main thread** (a request made there is refused), and **the
  address is never written to the log**: a calendar's link is a secret.

### The one address that comes from another program

The address of a song's cover comes from Spotify, which was asked for it, and is
then asked of the internet. It is asked only if it passes `NetRules.allowed`
**and** its host is one of Spotify's own picture hosts
(`MusicLogic.artAllowed`); any other address is dropped. The answer must be a
picture macOS can decode, of at most 3 MB; it is drawn and never written to
disk. Music's cover does not come from the internet: Music hands over the
picture's bytes.

### What comes back is not trusted

- **A calendar file** is only read as text. A link is checked before it is
  kept: what is not a calendar (a web page, for instance) is refused and
  nothing of it is kept. At most 20,000 events are read from one file, a
  repeating event is laid out at most 1,000 times, and only events from 62
  days back to 400 days ahead are held, in memory. An event's text is drawn;
  it is never opened or run.
- **A picture's name becomes part of a file name and of an address,** so only
  plain names are taken (`WallSources.safeID`): one of three known beginnings,
  ASCII letters, digits, `.`, `_` and `-`, no `..`, at most 120 bytes.
  Anything else in a service's list is dropped, and so is what comes after its
  first 64 pictures.
- **A picture must start as a JPEG or a PNG does;** anything else is refused.
  A full picture is never written as it came: it is decoded, cut to the
  screen's size and written anew as a JPEG. A small card is written as it
  came, after the same check and under the 4 MB limit.
- **Wallpapers are written through `FileGate`,** into `wallpapers/` in the data
  folder and nowhere else. Nothing fetched is ever run or opened with another
  app, apart from an update of Condu itself (see "Updates").
- What remains: pictures from the internet are decoded by macOS' own ImageIO
  inside the app, as in any app that shows pictures from the web.
- From Wallhaven only pictures the service marks as safe for work are asked
  for, and each answer is checked for that mark again. That mark is the
  service's own; Condu cannot vouch for it.

### In tests

A Condu started with `--e2e` never reaches the internet by itself: its requests
go to a small server the test starts on 127.0.0.1 (`CONDU_NET`, not read at all
without `--e2e`), or nowhere. Only a test run by hand asks the real services
(`CONDU_NET=live`). It also gets stand-ins for what reaches into
macOS: the players, the switches, the desktop picture, the Keychain, the screen,
Notification Centre, what runs and every started program but one: `ditto`
really runs, on an archive the test made itself. So a test changes
nothing on the Mac it runs on. What stays real there: the list of apps and the
search for files, the list of drives, the converter (on files the test made)
and the clipboard, for which the tests name one of their own. How that works is
in [the rules for tests](.claude/rules/tests.md), what it leaves unproven in
[docs/TEST-PLANI.md](docs/TEST-PLANI.md) (in Turkish).

## The end-to-end control socket

The tests drive the app over a local Unix socket
(`Sources/ConduKit/App/ControlServer.swift`).

- The socket is opened **only** when the app is started with `--e2e <path>`.
  A normal start has no such channel; a network port is never opened.
- **The packaged app has no test mode at all.** `make package` builds with
  `-DSHIP`: `--e2e` ends the program with a message, and the code that would
  open the socket, put the stand-ins in place or read the tests' own update
  key is left out. The script stops if the app it
  built doesn't have that message in it.
- `--e2e` is refused without `--data-dir`, and with the usual data folder: on
  the user's own data whoever held the socket could have what is sealed there
  opened with the Keychain's key.
- The socket's path must be somewhere `FileGate` allows; otherwise it is not
  opened.
- The file mode is `0600`: only the user who started the app can connect.
- The socket file is deleted when the app quits.
- The commands do what the pointer and the keyboard can do; they give no extra
  rights. The summary the tabs give to the tests (`debugState`) holds counts
  and names, not content.

## Secret data

**The clipboard history is not secret data to Condu.** It lies in ordinary
files, without encryption. What it takes, what it leaves alone and how to switch
it off is in [PRIVACY.md](docs/PRIVACY.md#the-clipboard-history).

**Private copies, only if the user asks.** With `[clipboard] keep_private =
true`, text that a password manager marked as private is sealed before it
reaches the disk (`Sources/ConduKit/System/Seal.swift`); a private picture or
list of files is not kept at all. The text:

- CryptoKit AES-GCM with a 256-bit key made on this Mac.
- The key is a generic password in the login Keychain (service `dev.condu.mac`,
  account `clipboard-key`, label "Condu key for calendar links and private copies"), protected by the
  login password like everything in that file. It is not tied to this Mac: the
  login Keychain moves with a migration or a restored backup. (macOS offers
  "this device only" for the other kind of Keychain, which an app signed
  without an Apple team cannot use; in the login Keychain it is ignored.) Another
  account cannot read what was sealed, and Condu's files alone, copied to
  another Mac, do not open: the key is not among them. It is made the first time
  something is sealed; before that there is no Keychain item.
- A sealed entry is shown as dots, is never searched and cannot be dragged
  out. Copying it back puts the text on the clipboard marked as concealed
  again, and Condu does not take it a second time.
- If the key cannot be read, the entry cannot be opened; it is not shown in
  the clear and nothing else is affected.
- macOS ties the key to the app's signature. The releases are all signed by one
  Apple developer team, and the update from 0.1.0 to 0.2.0 asked nothing. A build
  without such a team (a certificate of one's own doesn't help here) is asked about
  after every change, like any other app. Condu
  reads the key quietly: while it does, macOS' questions are switched off for
  the app (`SecKeychainSetUserInteractionAllowed`), and where macOS would have
  to ask, the answer is simply no. Only `Sealer.unlock` lets it ask, and that
  runs only after the user pressed **Unlock…**, pasted a calendar's link or
  clicked a private copy. The password goes to macOS' own window; Condu never
  sees it. If the user says no, what was sealed stays as it is.
- With a data folder of its own (`--data-dir`, which the tests use) the key is
  a `0600` file `seal.key` in that folder instead, so a test never touches the
  user's Keychain. The sealing in such a folder protects nothing against
  someone who can read the folder; it exists so the same code can be tested.

The quiet reading and the making of the key are tested against a Keychain file
made for the test (`SealTests.swift`), including a key that belongs to another
program. Nothing else is ever done to the item: changing so much as its name
makes macOS ask.

**The links of followed calendars, always.** A calendar's secret link lets
anyone who has it read that calendar. It is sealed with the same key and in
the same way before `calendars.json` is written; the calendar's name and
colour beside it are not sealed. The link is not drawn after it was pasted,
is not in the summary the tests read, and is never logged (a calendar is
named by a number made for that run). If a link cannot be sealed, that
calendar is not kept, and the tab says so. A calendar whose link cannot be
opened (no key just now, or a file from another Mac) is not followed, but
stays in the file and in the list, with a lock. Following a
calendar is therefore the other thing that makes the Keychain item, under the
same label.

## Updates

The decision and what it leaves open:
[docs/adr/0009-kendini-guncelleme.md](docs/adr/0009-kendini-guncelleme.md) (in
Turkish). The code is `Sources/ConduKit/System/Updater.swift`.

It needs the public half of the makers' key in the program (`Updater.key`) and an
address in the settings (`[update] feed`; at first this project's releases on
GitHub). With either empty nothing is asked and nothing is installed. What was
tried for real is in [STATUS.md](docs/STATUS.md).

**When something goes online.** Looking fetches one small file, the feed (at most
16 KB): by itself only while "Look for updates" is on (off by default), otherwise
only on "Look now". The package is fetched only on "Install and restart", in Settings or on the
island's page about the update. Who is
asked, and how often, is in [PRIVACY.md](docs/PRIVACY.md#what-goes-online).

**What is checked, in this order:**

1. The feed is signed with the makers' key: ECDSA P-256 over the app's id, the
   version, the package's size and its SHA-256. Its other field, the package's
   address, is not signed; it must be https. What the version brings (`news`, since 0.4.0) has
   a signature of its own, over the app's id, the version and the lines. If that one is
   wrong the lines aren't shown; the update itself is judged without them.
2. The version is newer than the one that runs. An older one is not taken,
   however well signed.
3. After the click: Condu's app can be replaced by the user without a password,
   and doesn't run from the hidden copy macOS makes of a fresh download.
4. The package has exactly that size (at most 16 MB) and that SHA-256.
5. Unpacked in a work folder, it is an app whose code seal is whole, nested code
   included, with the id `dev.condu.mac` and the version of the feed.
6. Copied beside the old app as `Condu.app.new`, it passes the same look again.

The seal says that nothing was changed, not who made the app; that is what the
key is for.

**What a failure leaves.** Up to here the installed app has not been touched;
the work folder and the copy are removed. Then the new app's bytes are asked
onto the disk (`sync_volume_np`) and the two change places in one step
(`renamex_np` with `RENAME_SWAP`): at no moment is there no app under its
name, also when Condu is killed. What a power cut leaves is up to macOS' file
system; it was not tried. After the swap the old one, which now lies under
`Condu.app.new`, is deleted and Condu starts again. If Condu is quit while it
installs, the copy beside the app and the work folder stay: the next install
removes the first, the Tools tab the second once it is a day old.

An update for a newer macOS than this Mac has is not put in place (the app's
own `LSMinimumSystemVersion` says which): it could not start.

**What this does not stop.**

- A program that already runs as the user could change the new app between the
  last look and the swap; it could change the installed app without that too.
- Whoever has the private half of the key. It is made by `make update-key` on
  the Mac the releases are made on and lies in that user's login keychain, where
  a program running as that user can read it. It is never in the repository.
- Whoever controls the feed's address can hold a new version back.

An update that Condu fetched carries no quarantine mark, so Gatekeeper does not
stop it as it does a downloaded copy (looked at on macOS 26.3.1). The checks
above are what stands in its place.

## Reporting a vulnerability

Only the latest version gets fixes.

For a security vulnerability, please **do not** open a public issue. Use the
private security advisory route in the repository's "Security" tab; if that
route is closed, open an issue without details and ask for a private channel.

The report should have:

- what the problem is and what someone could do with it,
- the steps that show it,
- the Condu version, the macOS version and the Mac model.

Put nothing private in issues (file paths, network names, clipboard content).

Any finding that shows one of the rules above being broken (for example a way
for the app to write outside its own folders) counts as a security
vulnerability.
