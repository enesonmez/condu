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
  `CFPreferencesSet…`). It changes nothing in System Settings on the user's
  behalf; it only opens the page in question.
- It does not write to `/System`, `/Library`, `/usr`, `/bin`, `/sbin`, `/etc`,
  `/var`, `/opt`, `/Applications`, or to any part of the user's `~/Library`
  that is not its own.
- It does not change or hide the macOS Dock. It does not move, hide or close
  other apps' windows.
- It does not write a log to a file of its own. Debug output goes to stderr,
  only when the `CONDU_LOG` environment variable is set, and carries nothing
  that belongs to the user (clipboard text, titles, network names).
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
| The data folder: `~/Library/Application Support/Condu/` (or the one given with `--data-dir`) and below | settings, the tabs' data (notes, tasks, reminders, search history, shelf, clipboard history and its pictures, timer) |
| The temporary folder: `$TMPDIR/dev.condu.mac/` and below | intermediate files |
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

**Accepted if the user picked it:** a file or folder the user chose for a
result (`grant`), for example where a converted file is to be written. The
refusal list above applies here too. The converter comes in Phase 5; today
`grant` is not called for any place.

More rules:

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
| Writing files outside `FileGate` | `.write(to:`, `createFile(atPath`, `createDirectory(at`, `removeItem(at`, `moveItem(at`, `copyItem(at`, `replaceItem`, `FileHandle(forWritingTo`, `fopen(`, `trashItem`, `setAttributes` (allowed only inside `FileGate.swift`) |
| Starting a process that is not on the list | `Process()`, `NSTask`, `posix_spawn`, `system(` (allowed only inside `Sources/ConduKit/System/Run.swift`; that file does not exist yet, so today the app starts no process at all) |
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

- The app is ad hoc signed, with the hardened runtime on.
- Its only entitlement is `com.apple.security.automation.apple-events`: for
  sending Apple Events to Music, Spotify and System Events. Today no Apple
  Event is sent; the entitlement is there for Phase 4.
- Because of the ad hoc signature, macOS may reset the permissions that were
  given every time the app is rebuilt.

## What the app changes outside its own folder today

Nothing is written to disk outside the data folder. These are the things the
eight tabs of Phase 2 do beyond it, all with public APIs, all at user level,
and each only when the user does what the last column says:

| What | How | When |
|---|---|---|
| Puts something on the clipboard | `NSPasteboard` | a click on an entry of the Clipboard tab; Return on a sum in Search |
| Opens an app, a file, a folder, a System Settings page or a web address | `NSWorkspace.open` | a click or Return on a result or a tile |
| Shows a file in Finder | `NSWorkspace.activateFileViewerSelecting` | ⌘Return in Search; a click on a file on the shelf |
| Ejects a drive | `NSWorkspace.unmountAndEjectDevice` | the eject button next to a drive that can be ejected; if macOS refuses, the island says the drive is in use |
| Hands files, text or a picture to another app | AppKit drag and drop | dragging an entry out of the shelf or the clipboard list |
| Registers one key combination for itself | Carbon `RegisterEventHotKey` | at start, if the Search tab is switched on and `[search] hotkey` is not empty (⌥Space by default) |
| Plays the system sound "Glass" | `NSSound` | a timer ends |
| Adds one item to the login Keychain | `SecItemAdd` | only with `[clipboard] keep_private = true`, the first time a private copy is kept (see "Secret data") |

About dragging out with "Move": Condu only offers the file and says that a
move is allowed. The app the file is dropped on (Finder, usually) does the
moving; Condu itself never moves, copies or deletes a file of the user's. The
shelf keeps paths, not files.

About the key: the hot key service tells Condu that its own combination was
pressed and nothing else. No other key is seen, no event tap is installed and
no permission is needed. If macOS refuses the registration (another app
holds the combination, or the setting is no combination), Condu's key does
nothing and the island says so once.

## System changes that are allowed (later phases)

The user has allowed the following. All of them are at user level, are done
with public APIs and come in the phase shown; **today none of them is in the
code.**

| Change | How | Phase |
|---|---|---|
| Volume, output device, microphone | CoreAudio | 4 |
| Wi-Fi on/off, list of networks | CoreWLAN | 4 |
| Connecting/disconnecting a Bluetooth device | IOBluetooth | 4 |
| Dark mode | an Apple Event to System Events (Automation permission) | 4 |
| Brightness | step buttons only; there is no public API for the level | 4 |
| Wallpaper | `NSWorkspace.setDesktopImageURL` | 3 |
| Catching the volume and mute keys | `CGEventTap` (Accessibility permission); the level is shown in the island | 4 |
| Reading Notification Centre | the database is opened read-only (Full Disk Access) | 4 |
| Ending an app | `NSRunningApplication`; asks first, closes politely first, the user's own apps only | 4 |

For those with no public API (Bluetooth power, Night Shift, Focus, the
brightness level) the page in System Settings is opened. Touching the Dock is
among the things that are not allowed, and is not done.

## macOS permissions

All are optional. Without a permission, only that feature is greyed out and
says why. Today the app asks for no permission: nothing the eight tabs do
(reading the clipboard, asking the Mac's index for file names, the hot key,
drag and drop, the Keychain item) brings up a prompt from macOS.

| Permission | Which feature | Phase |
|---|---|---|
| Accessibility | catching the volume keys and showing the level in the island | 4 |
| Automation | asking Music and Spotify what is playing; dark mode | 4 |
| Full Disk Access | reading Notification Centre | 4 |
| Location | Wi-Fi network names (macOS counts these as location) | 4 |
| Bluetooth | the list of devices | 4 |
| Screen Recording | screenshots | 5 |

## What the app reads outside its own folder today

It does not write, it only reads:

- The measurements of the screens (notch, menu bar height).
- The **size and layer** of the windows on screen: to tell whether an app is
  full screen. Window names and contents are not read; that is why the Screen
  Recording permission is not needed.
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

What of this is kept, and where, is in [PRIVACY.md](PRIVACY.md).

## Network

**Today the app makes no network connection;** there is no network call in the
code. Two things hand an address to the user's browser, which then connects as
it always does: "Search the web for …" in Search
(`https://www.google.com/search?q=` and the words typed) and a tile in the AI
tab (that assistant's site). Both happen only on a click, and Condu sends
nothing itself.

Everything that is planned (each is for a feature the user switches on; no
cookies and no cache are kept):

| Endpoint | Feature | Phase |
|---|---|---|
| Open-Meteo | weather | 3 |
| LRCLIB | synced lyrics (off by default) | 3 |
| Bing, Wallhaven, Picsum | wallpapers | 3 |
| ICS addresses the user adds | calendars | 3 |
| The update feed | only if an address is given and "Look for updates" is on | 6 |

Adding an endpoint to the list means adding a row to the "What goes online"
table in the README and to [PRIVACY.md](PRIVACY.md).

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
  account `clipboard-key`, label "Condu clipboard key"), readable after the
  first unlock and bound to this device. It is made the first time something
  is sealed; before that there is no Keychain item.
- A sealed entry is shown as dots, is never searched and cannot be dragged
  out. Copying it back puts the text on the clipboard marked as concealed
  again, and Condu does not take it a second time.
- If the key cannot be read, the entry cannot be opened; it is not shown in
  the clear and nothing else is affected.
- With a data folder of its own (`--data-dir`, which the tests use) the key is
  a `0600` file `seal.key` in that folder instead, so a test never touches the
  user's Keychain. The sealing in such a folder protects nothing against
  someone who can read the folder; it exists so the same code can be tested.

Not proven: the Keychain path itself has not been run by any test (they all
use `--data-dir` or a temporary folder), and what macOS does with that item
when an ad hoc signed app is rebuilt has not been tried.

**Planned:** the secret links of followed calendars (Phase 3) will be sealed
the same way.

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
