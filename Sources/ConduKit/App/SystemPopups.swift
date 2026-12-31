// The short popups that come from the Mac itself: the volume and the
// microphone (Core Audio tells when they change), the charger going in or
// out, Wi-Fi joined or left, a Bluetooth device coming or going, and, with
// the Accessibility permission, the volume keys and Caps Lock.
//
// With that permission and `take_volume_keys`, Condu answers the volume
// keys itself, so macOS' own popup doesn't show as well. Without it nothing
// is taken from macOS: the level still shows here when it changes.
// Taken, they must be answered where the user looks: their level shows over an
// app in full screen too, and while the island is paused the keys are macOS'.
// Each source is listened to only while its popup is switched on.
//
// Wi-Fi and Bluetooth need no permission to be said: without Location or
// Bluetooth the popup has no name in it, with it the network's or device's own.

import AppKit
import ConduCore

final class SystemPopups {
    private let services: Services
    private let gate: FileGate
    private let show: (Popup) -> Void
    /// Whether the user put the island away: what it can't answer it doesn't take.
    private let paused: () -> Bool
    private var config = PopupsConfig()
    private var tokens: [String: Int] = [:]
    private var lastLevel: Double?
    private var lastMuted = false
    private var lastMic: Bool?
    /// When another output came into use.
    private var outputSince: UInt64?
    /// How long it may take to say its own level: headphones did within 0.25 s, in steps of their own (62.2% for 62.5%).
    private static let settlingMs: UInt64 = 1000
    private var lastBattery: Battery?
    private var lastWifi: (joined: Bool, name: String?) = (false, nil)
    private var lastDevices: [BluetoothDevice] = []
    private var lastWireless: Set<String> = []
    private var keys = false
    /// Which of them: the volume keys, which can be taken from macOS, and Caps Lock.
    private var heard = (taking: false, capsLock: false)
    private var observer: NSObjectProtocol?
    private var rests: NSObjectProtocol?
    private var away = false
    private var wantsTrust = false

    init(services: Services, gate: FileGate, paused: @escaping () -> Bool = { false }, show: @escaping (Popup) -> Void) {
        self.services = services
        self.gate = gate
        self.paused = paused
        self.show = show
        observer = NotificationCenter.default.addObserver(forName: ControlsPanel.usedBluetooth, object: nil, queue: .main) { [weak self] _ in
            guard let self = self else { return }
            self.follow(self.config)
        }
        rests = NotificationCenter.default.addObserver(forName: IslandController.awayChanged, object: nil, queue: .main) { [weak self] note in
            guard let self = self else { return }
            // Nobody allows anything while nobody is there.
            self.away = note.userInfo?["away"] as? Bool == true
            self.waitForTrust(self.wantsTrust)
        }
    }

    deinit {
        for o in [observer, rests] { if let o = o { NotificationCenter.default.removeObserver(o) } }
    }

    /// What is listened to now, for the tests to look at.
    var listening: [String] { tokens.keys.sorted() + (keys ? ["keys"] : []) }

    /// Whether the permission is looked up now and then, for the tests to look at.
    var looksForTrust: Bool { trust != nil }

    /// Follows the settings: listens to what has its popup switched on, and to nothing else.
    func follow(_ c: PopupsConfig) {
        config = c
        want("audio", c.volume || c.mic) {
            self.lastLevel = self.services.audio.volume
            self.lastMuted = self.services.audio.muted
            self.lastMic = self.services.audio.micMuted
            return self.services.audio.watch { [weak self] change in self?.sound(change) }
        } stop: { self.services.audio.unwatch($0) }
        want("power", c.power) {
            self.lastBattery = self.services.power.battery()
            return self.services.power.watch { [weak self] _ in self?.power() }
        } stop: { self.services.power.unwatch($0) }
        want("wifi", c.wifi) {
            self.lastWifi = (self.services.wifi.joined, self.services.wifi.name)
            return self.services.wifi.watch { [weak self] _ in self?.wifi() }
        } stop: { self.services.wifi.unwatch($0) }
        // The devices by name only once the user has used their list in Quick Controls, and while macOS allows
        // it: it may have forgotten that (Condu was rebuilt), and listening would then make it ask at the start.
        // Until then what can be seen without asking, without names.
        let used = ControlsPanel.file(gate).load(ControlsPanel.Kept()).bluetooth
        let wanted = c.bluetooth || c.bluetoothGone
        let named = wanted && used && services.bluetooth.permission == .allowed
        want("wireless", wanted && !named) {
            self.lastWireless = self.services.wireless.connected()
            return self.services.wireless.watch { [weak self] _ in self?.wireless() }
        } stop: { self.services.wireless.unwatch($0) }
        want("bluetooth", named) {
            self.lastDevices = self.services.bluetooth.devices()
            return self.services.bluetooth.watch { [weak self] _ in self?.bluetooth() }
        } stop: { self.services.bluetooth.unwatch($0) }
        // The keys: only with the permission, which is never asked for from here.
        let taking = c.volume && c.takeVolumeKeys
        let which = (taking: taking, capsLock: c.capsLock)
        if taking || c.capsLock {
            // (Anew when the permission went away, and when others are wanted.)
            if keys, which != heard || !services.keys.trusted { stopKeys() }
            if !keys {
                keys = services.keys.start(taking: taking, capsLock: c.capsLock, { [weak self] key in self?.key(key) ?? false }, lost: { [weak self] in self?.lostKeys() })
                heard = which
            }
        } else if keys {
            stopKeys()
        }
        waitForTrust(!keys && (taking || c.capsLock))
    }

    /// Not anew when another setting changed: following asks macOS for a permission, which takes some 35 ms.
    func configChanged(_ c: PopupsConfig) {
        if c != config { follow(c) }
    }

    func stop() {
        follow(PopupsConfig.none)
    }

    private func lostKeys() {
        keys = false
        waitForTrust(true)
    }

    private func stopKeys() {
        services.keys.stop()
        keys = false
    }

    private var trust: Timer?
    /// How often the permission is looked up while the keys are wanted and it isn't there.
    static let trustEvery: TimeInterval = 3

    /// The user may allow the keys at any time and in any way (macOS tells nobody): while they are wanted and
    /// not allowed the permission is looked up every few seconds, which takes macOS a hundredth of a millisecond.
    private func waitForTrust(_ wait: Bool) {
        wantsTrust = wait
        guard wait, !away else {
            trust?.invalidate()
            trust = nil
            return
        }
        guard trust == nil else { return }
        trust = Timer.main(SystemPopups.trustEvery, repeats: true, tolerance: SystemPopups.trustEvery / 3) { [weak self] _ in
            guard let self = self, self.services.keys.trusted else { return }
            self.follow(self.config)
        }
    }

    /// Looks again at what is allowed (the Mac woke; a setting changed).
    func again() {
        follow(config)
    }

    private func want(_ name: String, _ on: Bool, start: () -> Int, stop: (Int) -> Void) {
        if on, tokens[name] == nil { tokens[name] = start() } else if !on, let t = tokens[name] {
            stop(t)
            tokens[name] = nil
        }
    }

    private func sound(_ change: AudioChange) {
        let audio = services.audio
        switch change {
        case .volume, .device:
            let level = audio.volume, muted = audio.muted
            defer {
                lastLevel = level
                lastMuted = muted
            }
            if change == .device { outputSince = Now.uptimeMs }
            let settling = outputSince.map { Now.uptimeMs < $0 + SystemPopups.settlingMs } ?? false
            // Another output has another level: that is no change the user made.
            guard change == .volume, !settling, config.volume, let l = level, l != lastLevel || muted != lastMuted else { return }
            show(ControlsLogic.volumePopup(l, muted: muted))
        case .mic:
            let muted = audio.micMuted
            defer { lastMic = muted }
            guard config.mic, let m = muted, let before = lastMic, m != before else { return }
            show(ControlsLogic.micPopup(muted: m))
        }
    }

    /// A key on the top row. True: taken, macOS doesn't act on it.
    private func key(_ key: KeyEvent) -> Bool {
        let audio = services.audio
        switch key {
        case .capsLock(let on):
            if config.capsLock { show(ControlsLogic.capsPopup(on: on)) }
            return false
        case .volumeUp(let fine), .volumeDown(let fine):
            // An output without a level of its own is macOS' to answer.
            guard config.volume, config.takeVolumeKeys, !paused(), let level = audio.volume else { return false }
            let up: Bool
            if case .volumeUp = key { up = true } else { up = false }
            let next = ControlsLogic.stepped(level, up: up, fine: fine)
            if audio.muted, up { audio.setMuted(false) }
            audio.setVolume(next)
            lastLevel = next
            lastMuted = audio.muted
            answer(next, muted: audio.muted)
            return true
        case .mute:
            guard config.volume, config.takeVolumeKeys, !paused(), let level = audio.volume else { return false }
            let muted = !audio.muted
            audio.setMuted(muted)
            lastMuted = muted
            answer(level, muted: muted)
            return true
        }
    }

    private func answer(_ level: Double, muted: Bool) {
        var popup = ControlsLogic.volumePopup(level, muted: muted)
        popup.overFullscreen = true
        show(popup)
    }

    private func power() {
        let now = services.power.battery()
        defer { lastBattery = now }
        if config.power, ControlsLogic.powerChanged(lastBattery, now), let b = now { show(ControlsLogic.powerPopup(b)) }
    }

    private func wifi() {
        let now = (joined: services.wifi.joined, name: services.wifi.name)
        // Just joined and the name still on its way: macOS tells again when it is there.
        if now.joined, now.name == nil, services.wifi.namesAllowed { return }
        defer { lastWifi = now }
        guard config.wifi, let joined = ControlsLogic.wifiChange(lastWifi, now) else { return }
        show(ControlsLogic.wifiPopup(joined ? now.name : lastWifi.name, connected: joined))
    }

    private func wireless() {
        let now = services.wireless.connected()
        defer { lastWireless = now }
        if !now.subtracting(lastWireless).isEmpty {
            if config.bluetooth { show(ControlsLogic.bluetoothPopup(nil, connected: true, battery: nil)) }
        } else if !lastWireless.subtracting(now).isEmpty, config.bluetoothGone {
            show(ControlsLogic.bluetoothPopup(nil, connected: false, battery: nil))
        }
    }

    private func bluetooth() {
        let now = services.bluetooth.devices()
        defer { lastDevices = now }
        for change in ControlsLogic.bluetoothChanges(lastDevices, now) {
            if change.connected ? config.bluetooth : config.bluetoothGone {
                show(ControlsLogic.bluetoothPopup(change.device.name, connected: change.connected, battery: change.device.battery))
            }
        }
    }
}

extension PopupsConfig {
    /// Every popup switched off.
    static var none: PopupsConfig {
        var c = PopupsConfig()
        c.volume = false
        c.mic = false
        c.capsLock = false
        c.bluetooth = false
        c.bluetoothGone = false
        c.notifications = false
        c.wifi = false
        c.power = false
        c.takeVolumeKeys = false
        return c
    }
}
