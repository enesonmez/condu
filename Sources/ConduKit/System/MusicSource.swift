// Music and Spotify, for the Music tab. Two public ways are used and no
// other: the notice each player sends to every app when what plays changes
// (the song's name, artist and album come with it, and nothing has to be
// asked), and AppleScript for what a notice doesn't say (where playback is,
// the cover, the volume) and for the buttons. AppleScript needs the user's
// "yes" in macOS' own Automation question, once per player; without it the
// tab shows what the notices say and tells how to allow the rest.
//
// A player is never started from here: nothing is said to one that isn't
// running. What plays in a browser can't be seen: macOS has no public way.

import AppKit
import ConduCore

public enum MusicAnswer: Equatable {
    case track(Track)
    /// The player says it has stopped.
    case nothing
    /// It runs, but didn't say: too busy, or between two songs. What was known of it still holds.
    case noAnswer
    /// macOS didn't let Condu ask (Automation is not allowed).
    case notAllowed
    case notRunning
}

public protocol MusicSource: AnyObject {
    func running(_ player: MusicPlayer) -> Bool
    /// Calls `heard` on the main thread with what a player's notice says, until `unwatch`.
    func watch(_ heard: @escaping (MusicPlayer, [String: Any]) -> Void)
    func unwatch()
    /// Whether Condu may talk to the player. Never makes macOS ask.
    func permission(_ player: MusicPlayer) -> Permission
    /// Lets macOS ask the user, if nobody has answered yet, and waits for the
    /// answer: never on the main thread, and only after the user's click.
    func request(_ player: MusicPlayer) -> Permission
    /// Asks the player itself. Only with the permission: without it macOS would ask the user. Main thread.
    func ask(_ player: MusicPlayer) -> MusicAnswer
    /// False when the player didn't take it (not running, not allowed).
    func send(_ command: MusicCommand, to player: MusicPlayer) -> Bool
    /// The cover of what Music plays, as a picture's bytes. Main thread.
    func cover() -> Data?
}

public final class MacMusic: NSObject, MusicSource {
    private var heard: ((MusicPlayer, [String: Any]) -> Void)?
    /// What each player calls its notice; a test uses names of its own.
    private let notices: [MusicPlayer: String]
    private var quits: NSObjectProtocol?
    public override init() {
        notices = Dictionary(uniqueKeysWithValues: MusicPlayer.allCases.map { ($0, $0.notice) })
        super.init()
    }

    init(notices: [MusicPlayer: String]) {
        self.notices = notices
        super.init()
    }

    public func running(_ player: MusicPlayer) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: player.bundleID).isEmpty
    }

    public func watch(_ heard: @escaping (MusicPlayer, [String: Any]) -> Void) {
        unwatch()
        self.heard = heard
        // `.deliverImmediately`: macOS holds such notices back from an app that was in front once
        // (its Settings were opened) and no longer is, until it comes to the front again.
        for name in notices.values {
            DistributedNotificationCenter.default().addObserver(self, selector: #selector(noticed(_:)), name: NSNotification.Name(name), object: nil,
                                                                suspensionBehavior: .deliverImmediately)
        }
        // A player that is quit says nothing more: that counts as "stopped".
        quits = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { note in
            let id = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier
            if let player = MusicPlayer.allCases.first(where: { $0.bundleID == id }) { heard(player, ["Player State": "Stopped"]) }
        }
    }

    public func unwatch() {
        DistributedNotificationCenter.default().removeObserver(self)
        heard = nil
        if let q = quits { NSWorkspace.shared.notificationCenter.removeObserver(q) }
        quits = nil
    }

    @objc private func noticed(_ note: Notification) {
        guard let player = notices.first(where: { $0.value == note.name.rawValue })?.key else { return }
        var info: [String: Any] = [:]
        for (k, v) in note.userInfo ?? [:] { if let key = k as? String { info[key] = v } }
        heard?(player, info)
    }

    public func permission(_ player: MusicPlayer) -> Permission { Automation.look(player.bundleID, asking: false) }
    public func request(_ player: MusicPlayer) -> Permission { Automation.look(player.bundleID, asking: true) }

    /// The scripts that never change, compiled: that takes some 50 ms of the main thread, running one that is a tenth of a millisecond.
    private var compiled: [String: NSAppleScript] = [:]

    /// Runs a script; what it gave back, and macOS' error number (0 for none). (Internal, for the tests.)
    func run(_ source: String, keep: Bool = false) -> (NSAppleEventDescriptor?, Int) {
        var error: NSDictionary?
        let script = compiled[source] ?? NSAppleScript(source: source)
        let result = script?.executeAndReturnError(&error)
        // (One that failed is compiled anew the next time.)
        if keep { compiled[source] = error == nil ? script : nil }
        return (result, (error?[NSAppleScript.errorNumber] as? NSNumber)?.intValue ?? 0)
    }

    private static func values(_ list: NSAppleEventDescriptor) -> [Any] {
        guard list.numberOfItems > 0 else { return list.stringValue.map { [$0] } ?? [] }
        return (1...list.numberOfItems).compactMap { i -> Any? in
            guard let item = list.atIndex(i) else { return nil }
            switch item.descriptorType {
            case typeIEEE64BitFloatingPoint, typeIEEE32BitFloatingPoint: return item.doubleValue
            case typeSInt32, typeSInt16, typeUInt32, typeSInt64: return Double(item.int32Value)
            default: return item.stringValue ?? ""
            }
        }
    }

    public func ask(_ player: MusicPlayer) -> MusicAnswer {
        guard running(player) else { return .notRunning }
        let (result, error) = run(MusicLogic.askScript(player), keep: true)
        return MacMusic.answer(result.map(MacMusic.values), error: error, from: player)
    }

    /// What a script's result or macOS' error number means. (Internal, for the tests.)
    static func answer(_ values: [Any]?, error: Int, from player: MusicPlayer) -> MusicAnswer {
        if error == Automation.notPermitted { return .notAllowed }
        guard error == 0, let values = values else { return .noAnswer }
        if let track = MusicLogic.read(answer: values, from: player, nowMs: Int(Now.uptimeMs)) { return .track(track) }
        return values.first as? String == "stopped" ? .nothing : .noAnswer
    }

    public func send(_ command: MusicCommand, to player: MusicPlayer) -> Bool {
        guard running(player) else { return false }
        return run(MusicLogic.script(command, for: player)).1 == 0
    }

    public func cover() -> Data? {
        guard running(.music) else { return nil }
        let (result, error) = run(MusicLogic.artScript, keep: true)
        guard error == 0, let data = result?.data, data.count > 64 else { return nil }
        return data
    }
}

/// Players that are only told, for tests: nothing is ever said to a real one.
public final class ScriptedMusic: MusicSource {
    public var players: Set<MusicPlayer> = []
    public var answers: [MusicPlayer: MusicAnswer] = [:]
    public var art: Data?
    public private(set) var sent: [String] = []
    public private(set) var asked: [MusicPlayer] = []
    /// What macOS says about each; allowed unless told otherwise.
    public var permissions: [MusicPlayer: Permission] = [:]
    /// What the user answers when macOS asks.
    public var reply = Permission.allowed
    /// For which player macOS asked the user because it was let to.
    public private(set) var requested: [MusicPlayer] = []
    /// How often macOS would have asked out of nowhere: must stay 0.
    public private(set) var surprises = 0
    private var heard: ((MusicPlayer, [String: Any]) -> Void)?

    public init() {}

    public func running(_ player: MusicPlayer) -> Bool { players.contains(player) }
    public func watch(_ heard: @escaping (MusicPlayer, [String: Any]) -> Void) { self.heard = heard }
    public func unwatch() { heard = nil }
    public var watched: Bool { heard != nil }

    public func permission(_ player: MusicPlayer) -> Permission { players.contains(player) ? permissions[player] ?? .allowed : .unknown }

    public func request(_ player: MusicPlayer) -> Permission {
        guard permission(player) == .unasked else { return permission(player) }
        requested.append(player)
        permissions[player] = reply
        return reply
    }

    public func ask(_ player: MusicPlayer) -> MusicAnswer {
        if permission(player) == .unasked { surprises += 1 }
        asked.append(player)
        guard players.contains(player) else { return .notRunning }
        guard var answer = answers[player] else { return .nothing }
        if case .track(var t) = answer {
            t.updatedAtMs = Int(Now.uptimeMs)
            answer = .track(t)
        }
        return answer
    }

    public func send(_ command: MusicCommand, to player: MusicPlayer) -> Bool {
        if permission(player) == .unasked { surprises += 1 }
        guard permission(player) == .allowed, ![.notAllowed, .noAnswer].contains(answers[player]) else { return false }
        switch command {
        case .playPause: sent.append("\(player.rawValue) playPause")
        case .next: sent.append("\(player.rawValue) next")
        case .previous: sent.append("\(player.rawValue) previous")
        case .seek(let s): sent.append("\(player.rawValue) seek \(Int(s.rounded()))")
        case .volume(let v): sent.append("\(player.rawValue) volume \(v)")
        }
        return true
    }

    public func cover() -> Data? { art }

    /// As if the player had sent its notice.
    public func say(_ player: MusicPlayer, _ info: [String: Any]) { heard?(player, info) }
}

public extension Services {
    var music: MusicSource { self.get("music") { MacMusic() as MusicSource } }
}
