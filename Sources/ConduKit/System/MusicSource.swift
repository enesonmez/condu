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
    /// The player runs and plays nothing.
    case nothing
    /// macOS didn't let Condu ask (Automation is not allowed).
    case notAllowed
    case notRunning
}

public protocol MusicSource: AnyObject {
    func running(_ player: MusicPlayer) -> Bool
    /// Calls `heard` on the main thread with what a player's notice says, until `unwatch`.
    func watch(_ heard: @escaping (MusicPlayer, [String: Any]) -> Void)
    func unwatch()
    /// Asks the player itself. The first time, macOS asks the user. Main thread.
    func ask(_ player: MusicPlayer) -> MusicAnswer
    /// False when the player didn't take it (not running, not allowed).
    func send(_ command: MusicCommand, to player: MusicPlayer) -> Bool
    /// The cover of what Music plays, as a picture's bytes. Main thread.
    func cover() -> Data?
}

public final class MacMusic: MusicSource {
    private var observers: [NSObjectProtocol] = []
    private var quits: NSObjectProtocol?
    /// macOS' number for "this app may not send Apple events to that one".
    private static let notPermitted = -1743

    public init() {}

    public func running(_ player: MusicPlayer) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: player.bundleID).isEmpty
    }

    public func watch(_ heard: @escaping (MusicPlayer, [String: Any]) -> Void) {
        unwatch()
        let centre = DistributedNotificationCenter.default()
        observers = MusicPlayer.allCases.map { player in
            centre.addObserver(forName: NSNotification.Name(player.notice), object: nil, queue: .main) { note in
                var info: [String: Any] = [:]
                for (k, v) in note.userInfo ?? [:] { if let key = k as? String { info[key] = v } }
                heard(player, info)
            }
        }
        // A player that is quit says nothing more: that counts as "stopped".
        quits = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { note in
            let id = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier
            if let player = MusicPlayer.allCases.first(where: { $0.bundleID == id }) { heard(player, ["Player State": "Stopped"]) }
        }
    }

    public func unwatch() {
        observers.forEach { DistributedNotificationCenter.default().removeObserver($0) }
        observers = []
        if let q = quits { NSWorkspace.shared.notificationCenter.removeObserver(q) }
        quits = nil
    }

    /// Runs a script; what it gave back, and macOS' error number (0 for none).
    private func run(_ source: String) -> (NSAppleEventDescriptor?, Int) {
        var error: NSDictionary?
        let result = NSAppleScript(source: source)?.executeAndReturnError(&error)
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
        let (result, error) = run(MusicLogic.askScript(player))
        if error == MacMusic.notPermitted { return .notAllowed }
        guard error == 0, let list = result else { return .nothing }
        guard let track = MusicLogic.read(answer: MacMusic.values(list), from: player, nowMs: Int(Now.uptimeMs)) else { return .nothing }
        return .track(track)
    }

    public func send(_ command: MusicCommand, to player: MusicPlayer) -> Bool {
        guard running(player) else { return false }
        return run(MusicLogic.script(command, for: player)).1 == 0
    }

    public func cover() -> Data? {
        guard running(.music) else { return nil }
        let (result, error) = run(MusicLogic.artScript)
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
    private var heard: ((MusicPlayer, [String: Any]) -> Void)?

    public init() {}

    public func running(_ player: MusicPlayer) -> Bool { players.contains(player) }
    public func watch(_ heard: @escaping (MusicPlayer, [String: Any]) -> Void) { self.heard = heard }
    public func unwatch() { heard = nil }
    public var watched: Bool { heard != nil }

    public func ask(_ player: MusicPlayer) -> MusicAnswer {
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
        guard players.contains(player), answers[player] != .notAllowed else { return false }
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
