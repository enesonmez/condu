# Security

Condu's security model in one sentence: **the app cannot touch system files or
other apps' data; if it tried, three separate layers would catch it.** This
page describes that model, keeping what is in the code today apart from what
comes in later phases.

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
  device's connection, and light or dark (see "What the app changes outside
  its own folder today"). For everything else it only opens the page of
  System Settings in question.
- It starts a program in two cases only, both after a click or key of the
  user and both through one file, `Sources/ConduKit/System/Run.swift`, with a
  list that is written in that file: macOS' own `/usr/sbin/screencapture` for
  a screenshot, and LibreOffice's `soffice` to convert a spreadsheet or a
  presentation if the user installed LibreOffice in `/Applications`. There is
  no `osascript`, no shell and no other program; at launch and at rest it
  starts none. AppleScript is run inside the app. See "How Phase 5 starts a
  program and writes for the user".
- It never brings up a macOS permission question on its own, and no feature
  stops working for the rest of the app when a permission is missing (see
  "macOS permissions").
- It does not write to `/System`, `/Library`, `/usr`, `/bin`, `/sbin`, `/etc`,
  `/var`, `/opt`, `/Applications`, or to any part of the user's `~/Library`
  that is not its own.
- It does not change or hide the macOS Dock. It does not move, hide or close
  other apps' windows. It ends another app only from the Task Manager, only
  one of the user's own apps, and only after the user said so twice (see
  "Ending an app").
- It does not write a log to a file of its own. Debug output goes to stderr,
  only when the `CONDU_LOG` environment variable is set, and carries nothing
  that belongs to the user (clipboard text, titles, network names, a
  calendar's link or any other address that was asked, a notification's
  words, a song, an app's name).
- It does not update itself (see below).

## Why not the App Sandbox

With the App Sandbox on, macOS would give this guarantee. It cannot be used:
asking Music/Spotify through AppleScript, reading Notification Centre and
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
| Exactly `~/Library/LaunchAgents/dev.condu.mac.plist` | "start at login" on macOS 11–12 |

**Only during an update** (if the updater has called `grantOwnBundle`): the
app's own bundle and, next to it, `<bundle>.new` and `<bundle>.old`. The
updater is not written yet; today this permission is never given.

**Always refused** (even if the user picked it)

- `/` and the home folder itself
- `/System`, `/Library`, `/usr`, `/bin`, `/sbin`, `/etc`, `/var`,
  `/private/etc`, `/private/var`, `/opt`, `/cores`, `/dev`, `/Applications`,
  `/Network`, `/Volumes/Recovery` and everything below them
- everything under `~/Library` (apart from the two exceptions above): that is
  where other apps keep their settings and data

**Accepted if the user picked it:** a folder for a result. Since Phase 5 this
is `deliver(_:to:base:ext:create:)`, and it is the only way something Condu
made reaches a folder outside its own: the folder of a file the user gave to
convert, a folder the user chose with "Choose a folder…", or the screenshots
folder of the settings (`~/Pictures/Screenshots` at first; with `--data-dir`
a folder inside the data folder). The refusal list above applies here too:
system places and `~/Library` are refused whoever picked them (`canDeliver`).
(`grant`, the older way to allow a place, is still not called for any.)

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
- Writes are atomic: the file is first written next to its place, then moved
  into it.
- For a copy only the destination is checked; the source is only read.
- `freeName` never gives a name that exists ("report.pdf", "report 2.pdf"…):
  no file is ever overwritten.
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
for the following; if one is found, the gate fails:

| What is looked for | Examples |
|---|---|
| Asking for an administrator | `AuthorizationExecuteWithPrivileges`, `AuthorizationCreate`, `SMJobBless`, `SMAppService.daemon`, `with administrator privileges`, `sudo` |
| Private frameworks | `PrivateFrameworks`, `dlopen(`, `dlsym(`, `NSClassFromString`, `_CGS`, `MRMediaRemote`, `CBBlueLightClient`, `DisplayServices`, `CoreBrightness` |
| Changing another app's settings | `defaults write`, `CFPreferencesSetValue`, `CFPreferencesSetAppValue`, `UserDefaults(suiteName` |
| Installing for the whole Mac | `/Library/LaunchDaemons`, `/Library/LaunchAgents/`, `/etc/`, `kextload`, `systemextensionsctl`, `csrutil`, `spctl`, `tccutil` |
| Writing files outside `FileGate` | `.write(to:`, `createFile(atPath`, `createDirectory(at`, `removeItem(at`, `moveItem(at`, `copyItem(at`, `replaceItem`, `FileHandle(forWritingTo`, `fopen(`, `trashItem`, `setAttributes`, and since Phase 5 the low-level calls `renamex_np`, `copyfile(`, `rename(`, `unlink(`, `mkdir(` (allowed only inside `FileGate.swift`) |
| Letting a framework write a file itself | `CGImageDestinationCreateWithURL`, `CGPDFContextCreateWithURL`, `CGDataConsumer(url`, `AVAssetWriter(`, `AVAssetExportSession(`, `AVAudioFile(forWriting`, `ExtAudioFileCreateWithURL`, `.outputURL =` (allowed only inside `Sources/ConduKit/System/Convert.swift`, which hands them a work folder of the gate's) |
| Starting a process | `Process()`, `NSTask`, `posix_spawn`, `system(` (allowed only inside `Sources/ConduKit/System/Run.swift`, which starts only what its `RunTool` list names) |
| Asking the internet outside `Net` | `URLSession`, `URLRequest(`, `NSURLConnection`, `CFHTTP`, `CFStream`, `NWConnection` (allowed only inside `Sources/ConduKit/System/Net.swift`) |
| In the binary | the strings `PrivateFrameworks`, `AuthorizationExecuteWithPrivileges`, `SMJobBless` |
| Entitlements in the signature | `cs.disable-library-validation`, `cs.allow-unsigned-executable-memory`, `get-task-allow`, `files.all` |

On top of this, `scripts/check-compat.sh` checks that the binary links only to
libraries under `/System/Library/Frameworks/` and `/usr/lib/`: there is no
library embedded in the bundle or installed afterwards.

## Layer 3: the write fence test (planned, Phase 6)

The last of the end-to-end tests will run the app under a `sandbox-exec`
profile that refuses every write outside the allowed paths, and will go
through all the tabs. If the app tries to write outside the fence, the test
fails. If `sandbox-exec` does not work on that macOS version, the test is
reported as **skipped**, not as passed.

This test is not written yet. Today, at the end-to-end level, there is only
the `onlyItsOwnFilesAppearInTheDataFolder` scenario: it checks that nothing
appears in the data folder apart from the expected files.

## Signature and entitlements

- The app is signed with the hardened runtime on: with a certificate the
  person who builds it made for themselves (`make signing`), or ad hoc if there
  is none. Neither says anything to another Mac about who made the app.
- `make signing` puts a key that is good for signing programs only into the
  login keychain of whoever runs it. It needs no administrator and changes no
  trust settings. Whoever gets hold of that key can sign a program that macOS
  takes for Condu on that Mac, permissions included: it belongs in no
  repository and no message.
- Its only entitlement is `com.apple.security.automation.apple-events`: for
  sending Apple Events to Music, Spotify and System Events. Since Phase 4 it
  is used (see "AppleScript"). macOS still asks the user, once for each of
  the three, before the first event goes out.
- `Info.plist` carries the sentences macOS shows in its own questions: for
  Apple Events, for Location (the names of Wi-Fi networks) and for
  Bluetooth.
- Signed ad hoc, every build is another app to macOS, and the permissions given
  to the last one are refused to the next. Signed with the same certificate
  they stay.

## What the app changes outside its own folder today

Two kinds of file are written outside the data folder, both through
`FileGate.deliver` (see "How Phase 5 starts a program and writes for the
user"): a screenshot the user took, and a file the user had converted.
Nothing else is. These are the things the fifteen tabs and the popups do
beyond the data folder, all with public APIs, all at user level, and each only
when the user does what the last column says:

| What | How | When |
|---|---|---|
| Puts something on the clipboard | `NSPasteboard` | a click on an entry of the Clipboard tab; Return on a sum in Search |
| Opens an app, a file, a folder, a System Settings page or a web address | `NSWorkspace.open` | a click or Return on a result or a tile |
| Shows a file in Finder | `NSWorkspace.activateFileViewerSelecting` | ⌘Return in Search; a click on a file on the shelf |
| Ejects a drive | `NSWorkspace.unmountAndEjectDevice` | the eject button next to a drive that can be ejected; if macOS refuses, the island says the drive is in use |
| Hands files, text or a picture to another app | AppKit drag and drop | dragging an entry out of the shelf or the clipboard list |
| Registers one key combination for itself | Carbon `RegisterEventHotKey` | at start, if the Search tab is switched on and `[search] hotkey` is not empty (⌥Space by default); a second one for the screenshot key, see below |
| Plays the system sound "Glass" | `NSSound` | a timer ends |
| Adds one item to the login Keychain | `SecItemAdd` | the first time something is sealed: when a calendar is followed, or with `[clipboard] keep_private = true` when a private copy is kept (see "Secret data") |
| Changes the desktop picture, on every screen | `NSWorkspace.setDesktopImageURL` | a click on a card in the Wallpapers tab; once a day if the user switched "a new wallpaper every day" on (`[wallpapers] daily`, off by default) |
| Asks a service on the internet | `URLSession` (see "Network") | a calendar's link was pasted; a place was typed for the weather; the Wallpapers tab was opened, or "every day" is on; lyrics were switched on; the Music tab was used while Spotify plays |
| Sets the volume and mute of the output in use | Core Audio (`AudioObjectSetPropertyData`: the device's main volume and mute) | the volume line or the mute button in Quick Controls is used; a volume key is pressed, if Condu was given Accessibility and `take_volume_keys` is on |
| Makes another sound output the one in use | Core Audio (the default output device) | a click on an output in Quick Controls |
| Mutes or unmutes the microphone | Core Audio (the default input device's mute) | the Microphone tile |
| Switches Wi-Fi on or off | CoreWLAN (`CWInterface.setPower`) | the switch at the top of the Wi-Fi list |
| Connects or disconnects a paired Bluetooth device | IOBluetooth (`openConnection`, `closeConnection`) | "Connect" or "Disconnect" beside a device in the Bluetooth list |
| Switches the Mac between light and dark | an Apple Event to System Events (see "AppleScript") | the Dark mode tile |
| Tells Music or Spotify to play, pause, skip, seek or set its own volume | an Apple Event to that player (see "AppleScript") | the buttons, the seek line and the volume line in the Music tab |
| Takes the volume and mute keys from macOS | a `CGEventTap` (see "The event tap") | at start and when the settings change, only if the user added Condu under Accessibility and `[popups] volume` and `take_volume_keys` are on |
| Asks an app to quit, or forces it | `NSRunningApplication.terminate()`, `forceTerminate()` (see "Ending an app") | "End", and after it "Force end", in the Task Manager |
| Starts macOS' screenshot tool and saves its picture | `screencapture` through `Run.swift`; the file through `FileGate.deliver` into `~/Pictures/Screenshots` (or `[screenshots] folder`) | **Area** or **Screen** in the Tools tab, or the screenshot key |
| Puts the screenshot on the clipboard | `NSPasteboard` | the same, with `[screenshots] copy = true` (the default), for a picture of at most 24 MB |
| Registers a second key combination for itself | Carbon `RegisterEventHotKey` | while the Tools tab is switched on and `[screenshots] hotkey` is not empty (⌃⇧4 by default) |
| Converts a file and saves the result next to it | macOS' own frameworks (ImageIO, AVFoundation, PDFKit, AppKit's document reader); the file through `FileGate.deliver` | a chip in the Tools tab, after files were dropped or chosen |
| Starts LibreOffice | `soffice` through `Run.swift`, on a copy of the file in Condu's work folder | a chip for a spreadsheet, a presentation or PDF into Word, only if LibreOffice is in `/Applications` |

About the desktop picture: it is changed with the one public call and nothing
else; no setting of macOS is written and no file of the system's wallpaper
store is touched. The picture put up is a file in Condu's own `wallpapers/`
folder. Before the first change Condu remembers, for every screen, the path of
the user's own picture and how it was fitted (`wallpapers/kept.json`); if
that cannot be written, nothing is changed. The user's file is never copied,
moved, changed or deleted, and "Yours" gives macOS that same path again. What
the public call cannot promise: macOS changes only the Space in front, and a
dynamic or animated system wallpaper may come back as a still picture. Putting
a picture up and the one before it back has been run on a real desktop, by
hand in the app and by the one live test, with an ordinary picture file each
time; "Yours" with a dynamic or aerial system wallpaper has not been tried.

About dragging out with "Move": Condu only offers the file and says that a
move is allowed. The app the file is dropped on (Finder, usually) does the
moving; Condu itself never moves, copies or deletes a file of the user's. The
shelf keeps paths, not files.

About the key: the hot key service tells Condu that its own combination was
pressed and nothing else. No other key is seen, no event tap is installed and
no permission is needed. If macOS refuses the registration (another app
holds the combination, or the setting is no combination), Condu's key does
nothing and the island says so once.

## How Phase 4 reaches into macOS

The user allowed the changes in the table above; all are at user level and
done with public APIs. Four of the ways deserve their own description.
**None of the four has been run against the real thing yet:** in the tests
each stands behind an adapter that is replaced by a scripted one. What is
written here is what the code does.

### AppleScript

- Scripts are run inside the app with `NSAppleScript`. No process is started
  and `osascript` is not used.
- There are exactly three addressees: Apple's Music (`com.apple.Music`),
  Spotify (`com.spotify.client`) and System Events. The texts are fixed in
  the code (`MusicLogic.askScript`, `MusicLogic.script`, `MusicLogic.artScript`
  and the script in `MacAppearance`); the only things put into them are a
  number of seconds for seeking, a volume from 0 to 100, and `true` or
  `false` for dark mode. Nothing the user typed and nothing that came from
  the internet or from a player becomes part of a script.
- **A player is never started.** Before any script Condu looks whether that
  player runs; one that does not is not addressed. (System Events is macOS'
  own helper without a window; macOS starts it when it is addressed.)
- A player is asked only once the user has allowed it. Before every script
  Condu looks whether it may (`AEDeterminePermissionToAutomateTarget` without
  asking); macOS' question comes only from "Allow…" in the Music tab or one of
  the player's buttons. Until then only the notices the players send to every
  app are used. System Events is addressed only when the Dark mode tile is
  pressed.
- Scripts run on the main thread, as Apple requires, with a timeout written
  into each (2 seconds for the players, 3 for System Events), so a player
  that does not answer cannot hold the app for long.
- macOS asks the user once per addressee (Automation). If the answer is no,
  macOS gives error -1743: the Music tab then shows what the notices say and
  how to allow the rest, the Dark mode tile says macOS did not let it, and
  nothing is shown as done.
- What comes back from a player is treated as data: text is drawn, numbers
  are clamped, the cover is decoded as a picture. A cover's address from
  Spotify is fetched only if it is https and on one of Spotify's own picture
  hosts (see "Network").

### The event tap

- Installed only if `AXIsProcessTrusted()` says the user added Condu under
  Privacy & Security, Accessibility. Condu never requests that permission
  and never brings up its question; it only looks, when it starts and when
  the settings change.
- Installed only while a popup needs it: `[popups] volume` together with
  `take_volume_keys`, or `caps_lock`. Otherwise there is no tap, with or
  without the permission. A Condu started with `--e2e` never installs one.
- The tap is given a mask of **two kinds of events and no others**: the
  system-defined events the top-row media keys send, and changes of the
  modifier flags. Ordinary key-down and key-up events are not in the mask:
  macOS never hands the tap a letter, a digit or anything typed.
- Of the media keys Condu acts on three (volume up, volume down, mute) and
  passes every other event on untouched. Of the modifier changes it looks at
  Caps Lock only, and always passes the event on.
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

- Off until the user switches it on (`[notifications] system`, false by
  default).
- macOS keeps Notification Centre in an SQLite file
  (`~/Library/Group Containers/group.com.apple.usernoted/db2/db` on newer
  versions; under the user's own temporary folder on older ones). An app can
  read it only with Full Disk Access, which only the user can give.
- The file is opened with `SQLITE_OPEN_READONLY` and queried with one fixed
  `SELECT` for the newest 200 records. Condu sends it no statement that
  writes: no record is deleted or marked, and the centre is not told
  anything; "close" in the tab only shortens Condu's own list. A test checks
  that a database it made itself is byte for byte the same after being read.
  Not looked at: the code expects macOS to keep this database in write-ahead
  mode (it watches the `-wal` file), and with such a database SQLite's own
  reader may use the shared-memory file beside it (`-shm`) for its locks.
  Whether it does so here, on a real Notification Centre, has not been
  observed.
- Condu also watches the file beside it (`-wal`) for changes, with a
  file-system event source that carries no data, and reads again 0.6 seconds
  after the last change.
- The file's layout is macOS' own and not documented. When a query does not
  fit, the adapter answers "unreadable" and the tab says so; it does not
  guess. The layout on macOS 26 has not been seen.
- What is read is held in memory only. It is not written to disk, not
  logged, and not part of what the tests can read.
- This is the only use Condu makes of Full Disk Access. `FileGate` is not
  widened by it: the permission lets macOS allow reads, and every write
  still goes through the gate, which refuses all of `~/Library` but Condu's
  own folder.

### Left out, because there is no public way

Switching Bluetooth itself, Night Shift and Focus; reading or setting the
brightness; what plays in a browser; how busy the graphics processor is; a
Bluetooth device's battery; dismissing a notification in Notification Centre.
The tiles for the first four open the page of System Settings. Joining a
Wi-Fi network is not offered either (it needs the network's password).
Touching the Dock is among the things that are not allowed, and is not done.

## macOS permissions

**All are optional, and none is asked for on the app's own initiative.** A
question from macOS appears only as the direct result of something the user
just did, and the Accessibility and Full Disk Access permissions are never
requested at all: the user adds Condu in System Settings. Without a
permission only that feature is affected; it shows what it can and says how
to allow the rest.

| Permission | Which feature | What brings up macOS' question | Without it |
|---|---|---|---|
| Automation: Music, Spotify | the place in the song, the cover, the player's volume, the buttons | pressing "Allow…" in the Music tab, or one of that player's buttons, while it runs | title, artist and album from the players' notices; the buttons change nothing |
| Automation: System Events | switching dark mode | pressing the Dark mode tile for the first time | the tile says macOS did not let it |
| Accessibility | taking the volume and mute keys; the Caps Lock popup | nothing: never requested. **Settings, Data & about** has a button that opens the page | the level still shows when it changes, beside macOS' own popup; no Caps Lock popup |
| Full Disk Access | reading Notification Centre, read only | nothing: never requested. The tab and **Settings, Notifications** have a button that opens the page | the tab lists only Condu's own notices and says why |
| Location | the names of Wi-Fi networks (macOS counts these as location; no position is ever asked for) | pressing "Allow…" in the Wi-Fi list | the list says macOS does not tell the names; the Wi-Fi switch still works |
| Bluetooth | the list of paired devices, connecting, disconnecting, the popup when one connects | opening the Bluetooth list; IOBluetooth is not touched before that, nor while macOS would have to ask (`CBManager.authorization`) | the list says so and how to allow it |
| Screen Recording | screenshots: macOS' tool shows other apps' windows only if the app that started it has this permission | pressing **Area** or **Screen**, or the screenshot key (`CGRequestScreenCaptureAccess`), and never opening the tab; where it stands is looked up before every picture (`CGPreflightScreenCaptureAccess`) and nothing about it is remembered | no picture is taken; the tile says how to allow it and has a button that opens the page; macOS needs a restart of Condu to count the permission |

Nothing else the tabs do (reading the clipboard, asking the Mac's index for
file names, the hot key, drag and drop, making the Keychain item, requests to the
internet, changing the desktop picture, measuring the Mac, being told which
app is in front, reading and setting the volume, reading the battery and
whether Wi-Fi is on) brings up a prompt from macOS. One more prompt can come
from macOS on its own: with `theme = "wallpaper"` Condu reads the desktop's
picture, and if that file is in the Desktop, Documents or Downloads folder,
in iCloud Drive or on another drive, macOS asks the user whether Condu may
read that folder. If the answer is no, the theme has no colours to take and
nothing else is affected. The Wallpapers tab does not read a picture of the
user's that is in one of those places (`WallDesk.readsWithoutAsking`). The
question about Condu's own Keychain item comes only after a click (see "Secret
data").

Whether a permission is there is asked of macOS each time, by calls that never
bring up a question, and not remembered: macOS ties it to the very build it was
given to, so after a rebuild or an update it may be gone, and a remembered
"yes" would bring up the question out of nowhere. The one thing kept is that
the Bluetooth list was used, `{"bluetooth": true}` in `controls.json`. Seen on
the test Mac: the questions for Music, Spotify and Bluetooth. Not seen: those
for System Events and Location.

## What the app reads outside its own folder today

It does not write, it only reads:

- The measurements of the screens (notch, menu bar height).
- The **size and layer** of the windows on screen: to tell whether an app is
  full screen. Window names and contents are not read; that is why this
  needs no Screen Recording permission. The permission is used only for
  screenshots, and then macOS' own tool is what looks at the screen.
- While the island is open, the fact that somewhere else was clicked (to close
  the island). Where or what was clicked is not used; keystrokes are not
  listened to.
- The Mac's accent colour and preferred languages.
- **The names of the apps** in the Applications folders (`/Applications`,
  `/System/Applications`, their `Utilities`,
  `/System/Library/CoreServices/Applications`, the user's own
  `~/Applications`), one folder deep, when the Search tab is opened.
- **File names and paths from the Mac's own index** (Spotlight's, through
  `NSMetadataQuery`), for what is typed into Search: by name only, within the
  home folder, at most 60 results. Paths under `~/Library`, inside an app and
  hidden ones are thrown away. Nothing is read from inside a file. Switched
  off with `[search] files = false`.
- **The icon** of an app or file that is shown (Search, the shelf, a tile of
  the user's own in the AI tab), and whether a path still exists.
- **The clipboard**, while the history is on: its change counter every 0.7
  seconds, and its content when the counter moved. What was there before Condu
  started is not taken. Copies marked with `org.nspasteboard.ConcealedType`
  (and 1Password's own type) are dropped unless `keep_private` is on; those
  marked transient or auto-generated are always dropped.
- **The mounted drives**: their names, sizes and free space, while the Widgets
  tab is open.
- **The paths of files dragged onto the island** (not their content).
- **The clipboard's text, once,** when "Paste link" is pressed in "Your
  calendars", whatever the clipboard history is set to.
- **What each screen's desktop shows:** the picture file's path and how it is
  fitted (`NSWorkspace.desktopImageURL`, `desktopImageOptions`), and the size
  of the largest screen in pixels; when the Wallpapers tab is opened, while
  "a new wallpaper every day" is on, and while the theme is "wallpaper".
- **The desktop's picture itself,** in two cases: with `theme = "wallpaper"`
  it is read, made 64 by 64 pixels and looked at for its main hue (when Condu
  starts, when Condu changed the picture, when the Space changes, when the Mac
  wakes); and the Wallpapers tab reads the user's own wallpaper to draw its
  small card, unless the file is in a folder macOS guards.

Since Phase 5:

- **The files the user gives the converter** (a drop on the Tools tab, or macOS'
  own file window): each is opened and read to make the new file, and nothing
  else is done to it. A copy of one is made in a work folder only for
  LibreOffice. Their names are held in memory while the tab shows them and are
  never logged.
- **The screenshots folder,** when the Tools tab is opened and after each
  screenshot: its listing, and the two newest PNG files read small for the
  tab. Read only; dropped when the tab closes.
- **Where the Screen Recording permission stands,** before each screenshot
  (`CGPreflightScreenCaptureAccess`, which asks nothing), and which display the
  island is on. The screen itself is never read by Condu.

Since Phase 4:

- **Which app is in front,** while the Screen time tab is switched on (it is
  in a new Condu's list of tabs): the app's name and the path of its bundle
  (`NSWorkspace.frontmostApplication`), when macOS says another app came to
  the front, when the Mac sleeps or wakes or the screen goes off, and every
  15 seconds while the screen is on. With it: the names of the running apps
  that have a place in the Dock (every fourth look), how many seconds ago a
  key or the mouse was last touched (`CGEventSource.secondsSinceLastEventType`:
  a number, not the event), and whether anything holds the screen awake
  (I/O Kit's power assertions: a count). No window, title or document is
  read. Kept: names, bundle paths and milliseconds, 14 days,
  `screentime.json`.
- **What runs,** only while the Task Manager tab is open, once a second: the
  processors' load and the memory in use (Mach `host_statistics`), bytes
  moved by the disks (I/O Kit's block storage statistics) and by the network
  interfaces (`getifaddrs`), and for each process the user may read its
  path, processor time and memory (libproc: `proc_listallpids`,
  `proc_pid_rusage`, `proc_pidpath`), with the names macOS shows for running
  apps. Processes of other users cannot be read without administrator
  rights and are left out. Nothing is kept; all of it is dropped when the
  tab closes.
- **What plays in Music or Spotify:** the notices `com.apple.Music.playerInfo`
  and `com.spotify.client.PlaybackStateChanged`, which those players send to
  every app (title, artist, album, state, length), while the Music tab is
  switched on. Once the user has used the tab, also the player's own answer
  by AppleScript: the place in the song, its volume, the cover (from Music as
  picture bytes, from Spotify as an address). Held in memory only.
- **The Mac's switches,** while the Quick Controls tab is open: the volume
  and mute, the sound outputs and their names, the microphone's mute (Core
  Audio); whether Wi-Fi is on and the joined network's name, and with the
  Wi-Fi list open the networks in range every 8 seconds (CoreWLAN; the names
  only if the user gave Location); the battery (I/O Kit's power sources);
  light or dark (the user default `AppleInterfaceStyle`, read, never
  written); and, once the user has opened the Bluetooth list, the paired
  devices' names, addresses and whether they are connected (IOBluetooth).
- **The same sources, for the popups,** for as long as each popup is switched
  on under `[popups]`: Core Audio's notices of a changed volume, mute or
  microphone and I/O Kit's of a changed power source (both on by default);
  CoreWLAN's of a joined or left network (`wifi`, off by default);
  IOBluetooth's of a device connecting or disconnecting (only once the user
  has used the Bluetooth list). A popup that is switched off is not listened
  for.
- **Notification Centre's database,** only with `[notifications] system =
  true` and Full Disk Access; see "Reading Notification Centre". Held in
  memory only.
- **The icons** of the apps listed in the Task Manager, Screen time and
  Notifications tabs, and where an app with a given identifier is
  (`NSWorkspace.urlForApplication`).

What of this is kept, and where, is in [PRIVACY.md](PRIVACY.md).

## How Phase 5 starts a program and writes for the user

The decision and the alternatives: [docs/adr/0008-surec-baslatma-ve-sonuc-teslimi.md](docs/adr/0008-surec-baslatma-ve-sonuc-teslimi.md)
(in Turkish). What is written here is what the code does; **none of it has been
run against the real thing yet except one tiny screenshot** (the test
`CONDU_LIVE_SCREEN=1`, run by hand), and the real LibreOffice has never been
run at all.

### Starting a program (`Run.swift`)

- The list is the `RunTool` enum: `/usr/sbin/screencapture` and
  `/Applications/LibreOffice.app/Contents/MacOS/soffice`. A caller names a
  case, never a path. A new program is a new case, in that one file.
- A program is started by its full path with its arguments as a list: there is
  no shell, so nothing in a file's name can become a command. It is started
  only if it is a real file at exactly that place (no link that leads
  elsewhere), runnable, not writable by group or others, and owned by root or
  the user: if anybody could have put something else there, it is not started.
- It gets a small environment of its own (PATH, HOME, TMPDIR, USER, LOGNAME,
  LANG; nothing else of Condu's) and no input.
- It has a time limit: 300 seconds for macOS' picker, 20 for a whole screen,
  120 for LibreOffice. When it is up, or when the user presses Cancel, the
  program is asked to end and, 2 seconds later, ended for good.
- It is never started on the main thread (it would make the island stand
  still); the call refuses and gives nil there.
- What it prints is kept to 64 KB and used for the log only; the arguments are
  never logged.
- Both programs run with the user's own rights. Nothing is started with more.

### Screenshots

- macOS' tool takes the picture; Condu never reads the screen: no call that
  returns the screen's pixels is made anywhere in the code. Condu gets a file
  and puts it where the user's folder setting says, through `deliver`.
- **Screen Recording.** Without the permission macOS' tool would show only the
  desktop picture and Condu's own windows, so Condu takes no picture and says
  how to allow it. The permission is looked up before every picture with a call
  that asks nothing; macOS' own question is raised only by the user's click on
  **Area** or **Screen**, or by their screenshot key, never by opening the tab
  and never by Condu on its own. Nothing about it is remembered, because macOS
  ties it to the build. The user has to restart Condu after allowing it.
- The island closes first and the tool starts 0.4 seconds later, so the island
  is not in the picture.
- The screenshot key is registered with the same hot key service as ⌥Space (it
  sees no other key and needs no permission), only while the Tools tab is
  switched on. It is not registered with `--e2e`.
- The picture may go to the clipboard too (`[screenshots] copy`, on by
  default, at most 24 MB). Condu's own clipboard history then keeps that copy
  like any other copy, if the history is on; see [PRIVACY.md](PRIVACY.md).

### The converter

- Files come in by a drop on the island while the Tools tab is in front, or
  from macOS' own file window. Condu reads them and **never writes to, moves or
  deletes the original.**
- Every result is made in a work folder of the gate's (`workFolder()`, under
  the temporary folder) and then handed over with `deliver` (see "Layer 1"):
  beside the original, or in the folder the user chose when that one can't be
  written to. Nothing is overwritten; system places and `~/Library` are
  refused even if the user picked them.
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
  vouch for it, and a file it is given is a file the user chose. It has not
  been run for real in any test.
- The framework calls that write a file themselves (`AVAssetWriter`,
  `CGImageDestination…` and the like) are used only in `Convert.swift`, always
  into a work folder; the scan above looks for them elsewhere.

## Network

The app makes requests to the internet since Phase 3. **Nothing is asked
until the user does one of these:** pastes a calendar's link, types a place
for the weather, opens the Wallpapers tab (or switches "a new wallpaper every
day" on), switches synced lyrics on, or uses the Music tab while Spotify
plays. A fresh install that does none of them makes no connection at all;
one look at a normal start of the built app at the Phase 4 gate (12 seconds,
a fresh data folder) showed none, and so did one at the Phase 5 gate (10
seconds). Phase 5 added no host: the screenshots and the converter ask the
internet nothing, and the "Get LibreOffice" chip only hands libreoffice.org's
download page to the user's browser.
The app never listens on a network port.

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
- **Three headers are Condu's own:** `User-Agent: Condu/0.1.0`,
  `Accept-Language: en` and `Accept: */*`. The second is there so that the
  list of languages the Mac prefers, which `URLSession` would otherwise put
  on every request, does not go out. The end-to-end tests
  check that no cookie, no `Authorization` and no `Referer` goes out.
- **An answer larger than the caller's limit is refused:** before reading,
  when the server says how long it is; otherwise as soon as it grows past the
  limit, and what was read is thrown away. The limits: 10 MB for a calendar
  file, 40 MB for a full picture, 4 MB for a small card, 3 MB for a song's
  cover, 8 MB for JSON.
- **Only an answer with a 2xx status counts.** Anything else, no answer within
  20 seconds, or any error is "nothing" to the caller; `Net` itself never
  tries again.
- **Never on the main thread** (a request made there is refused), and **the
  address is never written to the log**: a calendar's link is a secret.

### Who is asked

| Host | For | Asked when | What is sent |
|---|---|---|---|
| the host of each calendar link the user pasted | followed calendars | once to check the link; then at start and every 30 minutes | the link |
| `geocoding-api.open-meteo.com` | where the weather's place is | once per run, after a place was typed | the place's name |
| `api.open-meteo.com` | the weather | when the Widgets tab is opened, at most every 30 minutes | the position, rounded to two decimals |
| `wallhaven.cc`, `th.wallhaven.cc`, `w.wallhaven.cc` | seven wallpaper sections: the list, the cards, the full picture | when the section is looked at; a full picture on a click | the section's fixed search words, "safe for work only", the screen's size and shape, a page number |
| `www.bing.com` | the section Today | the same | the screen's size |
| `picsum.photos` | the section Photos | the same | the screen's size, a page number |
| `lrclib.net` | synced lyrics | only with `[music] lyrics = true` (off by default): when Music or Spotify starts another song, while the Music tab is switched on | the song's title, artist, album and length |
| `i.scdn.co`, and any other name ending in `.scdn.co` or `.spotifycdn.com` | the cover of what Spotify plays | once per song, only after the user has allowed Condu to ask Spotify (Automation) | a request for the picture at the address Spotify gave |

Nothing the user typed goes to the picture services, and nothing about the
user or their files goes to any of them. With lyrics on, LRCLIB learns which
songs are played on this Mac, one request per song; that is what the feature
is, and it is why it is off until asked for.

The cover's address is the one thing here that comes from another program
(Spotify, through AppleScript) and is then asked of the internet. It is
asked only if it passes `NetRules.allowed` (https, a host, no name or
password) **and** its host is one of the three patterns above
(`MusicLogic.artAllowed`); any other address is dropped. The answer must be a
picture macOS can decode, of at most 3 MB; it is drawn and never written to
disk. Music's cover does not come from the internet: Music hands over the
picture's bytes.

Planned: the update feed, only if an address is given and "Look for updates"
is on (Phase 6).

Four things hand an address to the user's browser, which then connects as it
always does: "Search the web for …" in Search
(`https://www.google.com/search?q=` and the words typed), a tile in the AI tab
(that assistant's site), "Open Google / Outlook / Todoist" in "Your
calendars" (that service's own settings page) and "Get LibreOffice" in the
Tools tab (`https://www.libreoffice.org/download/`, shown only when
LibreOffice is not installed). All happen only on a click,
and Condu sends nothing itself.

Adding a host to the list means adding a row here, to the "What goes online"
table in the README and to [PRIVACY.md](PRIVACY.md).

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
  Anything else in a service's list is dropped.
- **A picture must start as a JPEG or a PNG does;** anything else is refused.
  A full picture is never written as it came: it is decoded, cut to the
  screen's size and written anew as a JPEG. A small card is written as it
  came, after the same check and under the 4 MB limit.
- **Everything is written through `FileGate`,** into `wallpapers/` in the data
  folder and nowhere else. Nothing fetched is ever run or opened with another
  app.
- What remains: pictures from the internet are decoded by macOS' own ImageIO
  inside the app, as in any app that shows pictures from the web.
- From Wallhaven only pictures the service marks as safe for work are asked
  for, and each answer is checked for that mark again. That mark is the
  service's own; Condu cannot vouch for it.

### In tests

A Condu started with `--e2e` never reaches the internet by itself. Its
requests go to the address in `CONDU_NET`, which must be `http://127.0.0.1`
with a port (a small server the test starts); a redirect is followed only
back to that port. Without `CONDU_NET` every request is answered with
nothing. The one exception is the value `live`, set by hand for the one check
that asks the real services. `CONDU_NET` is not read at all without `--e2e`.
The same copy of the app gets a desktop that is only remembered, so a test
never changes the real one.

Since Phase 5 it also gets a scripted runner, screen and file picker: a test
never starts a program (the `service` command `runner` reports what was asked,
which must be nothing), never takes a real screenshot and never opens macOS'
file window. Its screenshots folder is inside its own data folder. The
converter is the real one, working on made-up pictures the test makes in its
own folders.

Since Phase 4 the same copy also gets a scripted adapter in place of every
way into macOS described above (`AppServices.adapters`): which app is in
front, what runs, Notification Centre, the players, sound, Wi-Fi, Bluetooth,
the battery, light and dark, and the keys. An end-to-end test therefore
reads none of these from the Mac it runs on, asks no player, switches
nothing, ends no app and installs no event tap; the test tells each adapter
what to answer. The price is stated under "How Phase 4 reaches into macOS":
the real adapters behind a permission have not been run.

## The end-to-end control socket

The tests drive the app over a local Unix socket
(`Sources/ConduKit/App/ControlServer.swift`).

- The socket is opened **only** when the app is started with `--e2e <path>`.
  A normal start has no such channel; a network port is never opened.
- The socket's path must be somewhere `FileGate` allows; otherwise it is not
  opened.
- The file mode is `0600`: only the user who started the app can connect.
- The socket file is deleted when the app quits.
- The commands do what the pointer and the keyboard can do; they give no extra
  rights. The summary the tabs give to the tests (`debugState`) holds counts
  and names, not content.

## Secret data

**The clipboard history is not secret data to Condu.** `clipboard.json` and
the pictures in `clipboard/` are ordinary files in the data folder, with the
user's usual file permissions and without encryption. Anything that can read
the user's home folder can read them. That is why copies a password manager
marks as private are not kept at all by default, and why the history has one
switch that turns it off.

**Private copies, only if the user asks.** With `[clipboard] keep_private =
true`, text that a password manager marked as private is sealed before it
reaches the disk (`Sources/ConduKit/System/Seal.swift`):

- CryptoKit AES-GCM with a 256-bit key made on this Mac.
- The key is a generic password in the login Keychain (service `dev.condu.mac`,
  account `clipboard-key`, label "Condu key for calendar links and private copies"), readable after the
  first unlock and bound to this device. It is made the first time something
  is sealed; before that there is no Keychain item.
- A sealed entry is shown as dots, is never searched and cannot be dragged
  out. Copying it back puts the text on the clipboard marked as concealed
  again, and Condu does not take it a second time.
- If the key cannot be read, the entry cannot be opened; it is not shown in
  the clear and nothing else is affected.
- macOS ties the key to the very build that made it, because the app isn't
  signed by an Apple developer team (a certificate of one's own doesn't help here). An updated or rebuilt Condu is asked about like any other app. Condu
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

The quiet reading and the making of the key are tested against a Keychain
file made for the test (`SealTests.swift`), including a key that belongs to
another program. Nothing else is ever done to the item: changing so much as
its name makes macOS ask. Seen by hand in the login Keychain: a calendar's
link was sealed; after a rebuild Condu started without a question, **Unlock…**
brought up macOS' window once, and after "Always Allow" the next start read
the key without one (macOS' own log says the same). Not proven: "Deny" in that
window; tests do that with a stand-in (`ScriptedSeal`).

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

## Updates (planned, Phase 6)

- Off by default; never runs while the feed address (`[update] feed`) is
  empty.
- Only an update signed with the project's key (CryptoKit P-256) is accepted.
- Nothing is installed without the user clicking.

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
