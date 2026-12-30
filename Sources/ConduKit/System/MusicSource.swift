// Music and Spotify, for the Music tab. Two public ways are used and no
// other: the notice each player sends to every app when what plays changes
// (the song's name, artist and album come with it, and nothing has to be
// asked), and Apple events for what a notice doesn't say (where playback is,
// the cover, the volume) and for the buttons. They need the user's
// "yes" in macOS' own Automation question, once per player; without it the
// tab shows what the notices say and tells how to allow the rest.
//
// The questions are the events AppleScript would send, made by hand: it runs on
// the main thread only, and Spotify takes some 150 ms for its ten answers. A
// button is one event, over in a millisecond or two, and still a script (whose
// compiling takes some 50).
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
    /// Where the player is on this Mac; nil when it isn't.
    func app(_ player: MusicPlayer) -> URL?
    /// Calls `heard` on the main thread with what a player's notice says, until `unwatch`.
    func watch(_ heard: @escaping (MusicPlayer, [String: Any]) -> Void)
    func unwatch()
    /// Whether Condu may talk to the player. Never makes macOS ask.
    func permission(_ player: MusicPlayer) -> Permission
    /// Lets macOS ask the user, if nobody has answered yet, and waits for the
    /// answer: never on the main thread, and only after the user's click.
    func request(_ player: MusicPlayer) -> Permission
    /// Asks the player itself. Only with the permission: without it macOS would ask the user. Called on the
    /// main thread and answered there, but later: the player may have gone on meanwhile.
    func ask(_ player: MusicPlayer, _ answered: @escaping (MusicAnswer) -> Void)
    /// False when the player didn't take it (not running, not allowed).
    func send(_ command: MusicCommand, to player: MusicPlayer) -> Bool
    /// The cover of what Music plays, as a picture's bytes. Waits for the answer: never on the main thread.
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

    public func app(_ player: MusicPlayer) -> URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: player.bundleID) }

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

    /// One question after the other, so the answers come in the order they were asked for.
    private static let queue = DispatchQueue(label: "dev.condu.mac.music", qos: .userInitiated)

    public func ask(_ player: MusicPlayer, _ answered: @escaping (MusicAnswer) -> Void) {
        guard running(player) else { return answered(.notRunning) }
        MacMusic.ask(player, at: NSAppleEventDescriptor(bundleIdentifier: player.bundleID), answered)
    }

    /// (Internal, for the tests, which answer themselves.)
    static func ask(_ player: MusicPlayer, at address: NSAppleEventDescriptor, _ answered: @escaping (MusicAnswer) -> Void) {
        queue.async {
            let answer = wait(for: player, at: address)
            DispatchQueue.main.async { answered(answer) }
        }
    }

    private static func wait(for player: MusicPlayer, at address: NSAppleEventDescriptor) -> MusicAnswer {
        do {
            let states = ["kPSS": "stopped", "kPSP": "playing", "kPSp": "paused"]
            let told = try get(property("pPlS"), at: address).enumCodeValue
            let state = states.first { code($0.key) == told }?.value ?? ""
            guard state != "stopped" else { return answer([state], error: 0, from: player) }
            // The song itself, not "the current one" each time: that could be another one by the next question.
            let song = try get(property("pTrk"), at: address)
            var asked = [property("pPos"), property("pDur", of: song), property("pVol"),
                         property("pnam", of: song), property("pArt", of: song), property("pAlb", of: song)]
            if player == .spotify { asked.append(property("aUrl", of: song)) }
            return answer([state] + (try asked.map { value(try get($0, at: address)) }), error: 0, from: player)
        } catch {
            return answer(nil, error: (error as NSError).code, from: player)
        }
    }

    // MARK: Apple events, with the codes of the players' own dictionaries (`sdef`)

    private static func code(_ four: String) -> OSType { four.utf8.reduce(0) { $0 << 8 | OSType($1) } }

    /// What is asked for: a `want`, named by `data` in the way `form` says, of `container` (the app, if none).
    private static func thing(_ want: String, _ form: String, _ data: NSAppleEventDescriptor,
                              of container: NSAppleEventDescriptor?) -> NSAppleEventDescriptor {
        let record = NSAppleEventDescriptor.record()
        record.setDescriptor(NSAppleEventDescriptor(typeCode: code(want)), forKeyword: AEKeyword(keyAEDesiredClass))
        record.setDescriptor(NSAppleEventDescriptor(enumCode: code(form)), forKeyword: AEKeyword(keyAEKeyForm))
        record.setDescriptor(data, forKeyword: AEKeyword(keyAEKeyData))
        record.setDescriptor(container ?? .null(), forKeyword: AEKeyword(keyAEContainer))
        return record.coerce(toDescriptorType: typeObjectSpecifier) ?? record
    }

    private static func property(_ name: String, of container: NSAppleEventDescriptor? = nil) -> NSAppleEventDescriptor {
        thing("prop", "prop", NSAppleEventDescriptor(typeCode: code(name)), of: container)
    }

    /// Asks for one thing and waits for it, two seconds at most.
    private static func get(_ what: NSAppleEventDescriptor, at address: NSAppleEventDescriptor) throws -> NSAppleEventDescriptor {
        let event = NSAppleEventDescriptor(eventClass: AEEventClass(kAECoreSuite), eventID: AEEventID(kAEGetData), targetDescriptor: address,
                                           returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        event.setParam(what, forKeyword: keyDirectObject)
        let reply = try event.sendEvent(options: .defaultOptions, timeout: 2)
        guard let given = reply.paramDescriptor(forKeyword: keyDirectObject) else {
            let error = reply.paramDescriptor(forKeyword: AEKeyword(keyErrorNumber))?.int32Value ?? Int32(errAEDescNotFound)
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(error))
        }
        return given
    }

    private static func value(_ item: NSAppleEventDescriptor) -> Any {
        switch item.descriptorType {
        case typeIEEE64BitFloatingPoint, typeIEEE32BitFloatingPoint: return item.doubleValue
        case typeSInt32, typeSInt16, typeUInt32, typeSInt64: return Double(item.int32Value)
        default: return item.stringValue ?? ""
        }
    }

    /// What a player's values or macOS' error number mean. (Internal, for the tests.)
    static func answer(_ values: [Any]?, error: Int, from player: MusicPlayer) -> MusicAnswer {
        if error == Automation.notPermitted { return .notAllowed }
        guard error == 0, let values = values else { return .noAnswer }
        if let track = MusicLogic.read(answer: values, from: player, nowMs: Int(Now.uptimeMs)) { return .track(track) }
        return values.first as? String == "stopped" ? .nothing : .noAnswer
    }

    public func send(_ command: MusicCommand, to player: MusicPlayer) -> Bool {
        guard running(player), let script = NSAppleScript(source: MusicLogic.script(command, for: player)) else { return false }
        var error: NSDictionary?
        script.executeAndReturnError(&error)
        return error == nil
    }

    public func cover() -> Data? {
        guard running(.music) else { return nil }
        let first = MacMusic.thing("cArt", "indx", NSAppleEventDescriptor(int32: 1), of: MacMusic.property("pTrk"))
        let given = try? MacMusic.get(MacMusic.property("pRaw", of: first), at: NSAppleEventDescriptor(bundleIdentifier: MusicPlayer.music.bundleID))
        return given.flatMap { $0.data.count > 64 ? $0.data : nil }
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
    /// The players that are on this made-up Mac.
    public var apps: [MusicPlayer: URL] = [:]
    public func app(_ player: MusicPlayer) -> URL? { apps[player] }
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

    /// The answers wait in `late` until the test hands them on, as a real player's take their time.
    public var slow = false
    public var late: [() -> Void] = []

    public func ask(_ player: MusicPlayer, _ answered: @escaping (MusicAnswer) -> Void) {
        let answer = said(player)
        if slow { late.append { answered(answer) } } else { answered(answer) }
    }

    private func said(_ player: MusicPlayer) -> MusicAnswer {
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
