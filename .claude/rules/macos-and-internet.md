---
paths:
  - "Sources/ConduKit/System/**"
  - "Sources/ConduKit/App/**"
  - "Sources/ConduCore/{NetRules,MusicLogic,ControlsLogic,Notices,Wallpapers}.swift"
---

# Adapters onto macOS and the internet

What each permission is for and when macOS asks is in
[SECURITY.md](../../SECURITY.md#macos-permissions), what is read, kept and sent
in [PRIVACY.md](../../docs/PRIVACY.md), the list of adapters and the macOS call
behind each in [TEKNIK-TASARIM.md](../../docs/TEKNIK-TASARIM.md) (in Turkish),
section 17. Here is how to write the code.

## Adapters

- An adapter stands behind a protocol and is taken through `host.services`:
  `host.services.audio`, which is `get("audio") { MacAudio() as AudioSource }` in
  `Controls.swift`. Most have a scripted twin for tests in the same file
  (`ScriptedMusic`, `ScriptedControls`, …), which a test puts into
  `services.slots["audio"]`; those for the search, the clipboard and the drives
  are in `MoreTabsTests.swift` (`FakeSources`, `FakeBoard`, `FakeVolumes`).
- A tab does not call `NSPasteboard`, `URLSession`, Core Audio, CoreWLAN,
  `NSAppleScript` or `NSWorkspace`'s desktop calls directly. Whether a path
  exists and what its icon is come from `host.services.files` (`FileLook`),
  drives coming and going from `volumes.watch`. (Two tabs listen to
  `NSWorkspace`'s own notices directly: Calendar for the Mac waking up,
  Wallpapers for another Space coming to the front.)
- A source that several things listen to gives a token back from `watch`: keep it
  and hand it to `unwatch`, or the Mac is listened to for good. Which sources do is
  in TEKNIK-TASARIM.md, "Watchers"; a new one uses that type.
- `SystemPopups` listens to a source only while its popup is switched on.

## Slow work and requests

- Take the adapters on the main thread first (`let net = host.services.net,
  work = host.services.work`): the `Services` dictionary has no lock. Do the
  work in `work.run { … }` and come back with `work.main { … }`. Jobs that must
  go one at a time (changing the desktop, deleting files) use `work.inTurn`;
  the few AppKit calls in the middle of slow work go through `Work.onMain`.
  `WeatherTile.swift` is the plainest example, `WallpaperJobs.swift` the
  fullest.
- A request is `net.bytes(address, most:)` or `net.json(address)`; both give
  nil for anything that went wrong, and on the main thread. What may be asked
  at all is in `NetRules`. A new host means a new row in docs/PRIVACY.md and in
  "What goes online" in `docs/GUIDE.md`.
- A followed calendar's link is a secret. It is sealed before it is written and
  never goes into the log, a popup, `debugState()` or a test's output; `Net`
  never logs an address at all.

## Permissions

- **A feature that needs a permission never asks for it on its own.** Do nothing
  that brings up macOS' question until the user has done the thing the question
  belongs to. Without the permission show what can be shown and say how to allow
  the rest, with a button that opens the page of System Settings.
- **Opening a tab is not the user's yes:** the island opens on the tab used
  last, so resting the pointer on it would bring up the question.
- **Never remember that a permission was given**
  ([why](../../SECURITY.md#macos-permissions)). Look it up each time with a call
  that doesn't ask (`Permission`: `MusicSource.permission`,
  `BluetoothSource.permission`, `WifiSource.namesPermission`) and let macOS ask
  only from a click (`MusicSource.request`, in `work.run`, because it waits).
- `ScriptedMusic.surprises` and `ScriptedControls.bluetoothQuestions` count in
  tests how often macOS would have asked; the first must stay 0.
- Accessibility is only looked at (`Trust.full`, `Keys.swift`), never requested,
  and never with `AXIsProcessTrusted()`: that also says yes when the user allowed
  some apps only (macOS 27.3).
  macOS tells nobody that it was given, so `SystemPopups` looks again and again
  while the keys are wanted (`SystemPopups.trustEvery`).
- **An event tap that can take events freezes the Mac if it outlives the
  permission** ([how](../../SECURITY.md#the-event-tap)). `MacKeys` (`Keys.swift`)
  looks every second and tears it down with `CFMachPortInvalidate`. Never switch
  a tap back on without `Trust.full`, never add one elsewhere, and use
  `.listenOnly` for what is never taken. What macOS 27.3 counts as use of the
  permission shows only in its indicator: its log leaves out listening and reading.
  Trying by hand what happens when
  the permission is switched off needs a way out that needs no input, started
  before: `(sleep 60; killall Condu) &`.
- **The hardened runtime refuses some questions in silence** (Location, Apple
  Events, microphone, camera, contacts, calendars, photos) unless
  `Resources/Condu.entitlements` names them: the button then does nothing and
  no stand-in shows it; `locationd`'s or `tccd`'s log does. `make gates` checks
  it against `Info.plist`.
- **Keep one `CLLocationManager`.** A new one says "not determined" until macOS
  has answered, a moment later, through its delegate; until then the permission
  is `.unknown`, not `.unasked`.
- **IOBluetooth says "done" before it is**: after `closeConnection` a headset
  stays connected for a second or two. Wait until the device says so.
- **macOS asks once.** After a "no" a button that asks does nothing either:
  look the permission up and open System Settings when it is `.refused`.
- **Signature.** After a build signed ad hoc, or differently from the last one,
  the permissions have to be given once more
  ([why](../../SECURITY.md#signature-and-entitlements)). The old entry stays in
  System Settings, switched on, and is refused ("Failed to match existing code
  requirement" in `tccd`'s log); switching it off and on changes nothing. Only
  taking it out helps ("−", or `tccutil reset <service> dev.condu.mac`).
  `make app` signs with "Condu Local Signing" if that certificate is in the
  user's keychain (`scripts/signing.sh`), ad hoc otherwise (`CONDU_SIGN=-` asks
  for it).

## The Keychain

How the key is kept, and why macOS asks about it after every rebuild, is in
[SECURITY.md](../../SECURITY.md#secret-data).

- `seal` and `open` never let macOS ask: they give nil, and `sealer.asks` says
  why. Only `sealer.unlock()` lets it; call it in `work.run` (it waits for the
  answer) and only after the user's click.
- A certificate of one's own does not stop the question after a rebuild (tried
  on macOS 26).
- `kSecUseAuthenticationUIFail` and an `LAContext` without interaction do
  **not** stop that window for the login Keychain (tried on macOS 26);
  `SecKeychainSetUserInteractionAllowed` does, for reading only: changing
  anything about the item (even its name) asks all the same.
- Try such things on a Keychain in a `~/Library/Keychains` folder
  (`SealTests.swift` makes a home for it); elsewhere macOS is less strict.

## What macOS does that you would not expect

- **The desktop picture:** macOS says "done" at once and goes on reporting the
  old one for a moment (about 0.13 s). Never read it back right after a change:
  wait with `WallDesk.settled`. A fake that answers faster than the real thing
  hides this, so `MemoryDesktop` has `lag`.
- macOS changes the desktop picture of the Space in front only, and does not
  tell an app what other Spaces show or when the user changes the picture. That
  is why the 12 newest pictures are kept and why the "wallpaper" theme looks
  again only at set moments.
- **AppleScript** runs on the main thread, as Apple requires, so every script
  has a timeout written into it, and nothing is said to a player that is not
  running: `tell` would start it. Error -1743 means "not allowed". What needs an
  answer is asked with plain Apple events in the background instead
  (`MacMusic.ask`): Spotify answers about once a frame, and ten values held the
  island up for 150 ms.
- **Never listen to Core Audio with the block form**
  (`AudioObjectAddPropertyListenerBlock`). Swift gives C a new copy of the block
  at every call, so `…Remove…Block` finds nothing, returns no error, and the
  listeners pile up. `AudioEar` in `Controls.swift` uses the plain function
  form; `listeningAgainAfterAnotherDeviceDoesNotPileUp` checks it against the
  real Core Audio with a private device only the test's process sees.
- **A notice other apps send** (`DistributedNotificationCenter`) is listened to
  with `suspensionBehavior: .deliverImmediately` and the selector form of
  `addObserver`. The block form has no such choice, and macOS holds its notices
  back once the app has been in front and no longer is, which for Condu means
  from the first time its Settings were opened. A test that never brings the app
  to the front does not see it; `centre.suspended = true` does the same.
- **Notification Centre's database** has no documented layout. `MacNotices`
  opens it read-only; when a query does not fit it says `.unreadable` and the
  tab says so. Do not add guesses. Nothing read from it goes to disk, to the log
  or into `debugState()`. `[notifications] system` is false by default, because
  the first read is what touches a file macOS guards. macOS keeps the
  notifications of an app whose notifications are switched off, and the file
  does not tell them apart: on macOS 26.3.1 `presented` was 0 for shown and
  hidden ones alike, and `style` 0 for both a switched-off app and Mail shown
  only in Notification Centre (tried 21 December 2026). Do not filter on them.
- **The first IOBluetooth call holds the main thread until the user has answered
  macOS' question**, so the permission is already there when the call returns
  and nobody saw it change. Tell the others afterwards
  (`ControlsPanel.usedBluetooth`).
- **What needs no permission:** whether Wi-Fi is joined (`rssiValue`, not
  `ssid`), and Bluetooth keyboards, mice and sound devices coming and going
  (`MacWireless`). A popup without a name is better than none.
- **There is no public way** to read the graphics processor's load or a
  Bluetooth device's battery, or to switch Bluetooth itself, Night Shift, Focus
  or the brightness (rule 2). Do not look for one again.
- A key that works in every app (`Hotkeys`) is not registered with `--e2e`.
