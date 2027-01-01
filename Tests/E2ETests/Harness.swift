// Starts the built Condu.app with a data folder of its own and talks to it
// over the control socket (see Sources/ConduKit/App/ControlServer.swift).
// Nothing here touches the user's real Condu or its data.

import ConduCore
import Foundation
import ImageIO
import Testing

struct E2EError: Error, CustomStringConvertible {
    let description: String
}

final class Condu {
    /// The folder everything of this run lives in; removed at the end.
    let root: URL
    let data: URL
    private var process: Process?
    private var fd: Int32 = -1
    private var extraEnv: [String: String]
    private var extraArgs: [String]
    /// The app this run starts, when it is not the built one (a copy that may replace itself).
    private let own: URL?
    /// The Condu that took over from the one started here (see `takeOver`).
    private var heir: Int32 = 0
    /// A program and its arguments that the app is started under ("sandbox-exec", its profile).
    var launcher: [String] = []
    /// How the last run ended, once it did: "status 0" when it quit by itself, "signal 9" when it was killed.
    private(set) var ending = ""

    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static var bundle: URL {
        if let p = ProcessInfo.processInfo.environment["CONDU_APP"], !p.isEmpty { return URL(fileURLWithPath: p) }
        return repo.appendingPathComponent("build/Condu.app")
    }

    static var binary: URL { bundle.appendingPathComponent("Contents/MacOS/Condu") }

    /// The name of the clipboard this run's Condu watches instead of the user's.
    let boardName = "dev.condu.e2e.\(UUID().uuidString.prefix(8).lowercased())"

    var socket: String { data.appendingPathComponent("s").path }
    var configURL: URL { data.appendingPathComponent("config.toml") }

    /// `config` is written as config.toml before the app starts; `files` are
    /// other files of the data folder (name → text). With `first` it is the first start on this data, which Condu greets.
    init(config: String? = nil, files: [String: String] = [:], env: [String: String] = [:], args: [String] = [],
         bundle: URL? = nil, start: Bool = true, first: Bool = false) throws {
        own = bundle
        guard FileManager.default.isExecutableFile(atPath: Condu.binary.path) else {
            throw E2EError(description: "no app at \(Condu.bundle.path): run `make app` first")
        }
        let base = URL(fileURLWithPath: NSTemporaryDirectory()).resolvingSymlinksInPath()
        root = base.appendingPathComponent("ce-\(UUID().uuidString.prefix(8).lowercased())")
        data = root.appendingPathComponent("d")
        extraEnv = env
        extraArgs = args
        try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
        if let config = config { try config.write(to: configURL, atomically: true, encoding: .utf8) }
        let used = first ? [:] : ["state.json": "{\"tab\": \"\", \"version\": \"\(conduVersion)\"}"]
        for (name, text) in used.merging(files, uniquingKeysWith: { $1 }) {
            let url = data.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: url, atomically: true, encoding: .utf8)
        }
        if start { try self.start() }
    }

    deinit {
        stop()
        try? FileManager.default.removeItem(at: root)
    }

    func start() throws {
        let p = Process()
        let binary = own?.appendingPathComponent("Contents/MacOS/Condu") ?? Condu.binary
        let line = launcher + [binary.path, "--data-dir", data.path, "--e2e", socket] + extraArgs
        p.executableURL = URL(fileURLWithPath: line[0])
        p.arguments = Array(line.dropFirst())
        var env = ProcessInfo.processInfo.environment
        // The app speaks English in tests unless a test says otherwise.
        env["CONDU_LANG"] = "en"
        // A clipboard of the test's own: the user's is neither read nor changed.
        env["CONDU_PASTEBOARD"] = boardName
        for (k, v) in extraEnv { env[k] = v }
        p.environment = env
        p.standardOutput = FileHandle.nullDevice
        if env["CONDU_LOG"] == nil { p.standardError = FileHandle.nullDevice }
        try p.run()
        process = p
        let deadline = Date().addingTimeInterval(15)
        while Date() < deadline {
            if connect() { return }
            if !p.isRunning {
                stop()
                throw E2EError(description: "Condu quit while starting (\(ending))")
            }
            usleep(50_000)
        }
        throw E2EError(description: "Condu didn't open its control socket")
    }

    /// Quits the app the polite way and waits for it to be gone.
    func stop() {
        // (A Condu that took over and was not found in time may answer by now: it is not left running.)
        if fd < 0, process != nil, !isRunning { _ = connect() }
        if fd >= 0 {
            _ = try? ask("quit")
            close(fd)
            fd = -1
        }
        guard let p = process else { return }
        let deadline = Date().addingTimeInterval(5)
        while p.isRunning || (heir > 0 && kill(heir, 0) == 0), Date() < deadline { usleep(20_000) }
        if p.isRunning { p.terminate() }
        if heir > 0, kill(heir, 0) == 0 { kill(heir, SIGTERM) }
        p.waitUntilExit()
        ending = "\(p.terminationReason == .exit ? "status" : "signal") \(p.terminationStatus)"
        (process, heir) = (nil, 0)
    }

    /// The app started itself anew (after an update): waits for the new one, which has the socket now.
    func takeOver() throws {
        let before = pid
        close(fd)
        fd = -1
        let deadline = Date().addingTimeInterval(30)
        while Date() < deadline {
            if connect(), let now = (try? state())?["process"] as? Int, Int32(now) != before {
                heir = Int32(now)
                return
            }
            if fd >= 0 { close(fd) }
            fd = -1
            usleep(100_000)
        }
        throw E2EError(description: "no new Condu took the socket over")
    }

    /// `env` is added to what the app was started with.
    func restart(env: [String: String] = [:]) throws {
        stop()
        extraEnv.merge(env) { $1 }
        try start()
    }

    var isRunning: Bool { process?.isRunning ?? false }
    var pid: Int32 { process?.processIdentifier ?? 0 }

    private func connect() -> Bool {
        let s = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
        guard s >= 0 else { return false }
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(socket.utf8)
        guard bytes.count < MemoryLayout.size(ofValue: addr.sun_path) else {
            close(s)
            return false
        }
        withUnsafeMutableBytes(of: &addr.sun_path) { raw in
            for (i, b) in bytes.enumerated() { raw[i] = b }
        }
        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        let ok = withUnsafePointer(to: &addr) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(s, $0, size) } }
        guard ok == 0 else {
            close(s)
            return false
        }
        var tv = timeval(tv_sec: 20, tv_usec: 0)
        setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        var on: Int32 = 1
        setsockopt(s, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        fd = s
        return true
    }

    /// Sends a command and gives the answer whatever it says.
    func ask(_ cmd: String, _ args: [String: Any] = [:]) throws -> [String: Any] {
        guard fd >= 0 else { throw E2EError(description: "not connected") }
        var object = args
        object["cmd"] = cmd
        var line = try JSONSerialization.data(withJSONObject: object)
        line.append(0x0A)
        let sent = line.withUnsafeBytes { Darwin.write(fd, $0.baseAddress, line.count) }
        guard sent == line.count else { throw E2EError(description: "\(cmd): couldn't send") }
        var buffer = Data()
        var chunk = [UInt8](repeating: 0, count: 65536)
        while !buffer.contains(0x0A) {
            let n = Darwin.read(fd, &chunk, chunk.count)
            guard n > 0 else { throw E2EError(description: "\(cmd): no answer") }
            buffer.append(contentsOf: chunk[0..<n])
        }
        guard let reply = try JSONSerialization.jsonObject(with: buffer) as? [String: Any] else {
            throw E2EError(description: "\(cmd): the answer isn't JSON")
        }
        return reply
    }

    /// Sends a command that must work.
    @discardableResult
    func send(_ cmd: String, _ args: [String: Any] = [:]) throws -> [String: Any] {
        let reply = try ask(cmd, args)
        guard reply["ok"] as? Bool == true else {
            throw E2EError(description: "\(cmd) \(args): \(reply["error"] as? String ?? "failed")")
        }
        return reply
    }

    func state() throws -> [String: Any] { try send("state") }

    @discardableResult
    func open(_ tab: String) throws -> [String: Any] { try send("open", ["tab": tab]) }

    @discardableResult
    func click(_ action: String, fraction: Double = 0.5) throws -> [String: Any] {
        try send("click", ["action": action, "fraction": fraction])
    }

    @discardableResult
    func type(_ field: String, _ text: String, commit: Bool = false) throws -> [String: Any] {
        try send("type", ["field": field, "text": text, "commit": commit])
    }

    /// What the tab says it holds.
    func panel(_ tab: String, act: String? = nil) throws -> [String: Any] {
        var args: [String: Any] = ["tab": tab]
        if let act = act { args["act"] = act }
        return try send("panel", args)["panel"] as? [String: Any] ?? [:]
    }

    /// A picture of the island as it is now, as PNG data.
    func shot(_ name: String = "shot.png") throws -> Data {
        let url = data.appendingPathComponent(name)
        try send("shot", ["path": url.path])
        return try Data(contentsOf: url)
    }

    func readConfig() throws -> String { try String(contentsOf: configURL, encoding: .utf8) }

    func writeConfig(_ text: String) throws { try text.write(to: configURL, atomically: true, encoding: .utf8) }

    /// Asks again and again until `test` holds; false when it never did.
    func wait(_ seconds: Double = 5, _ test: ([String: Any]) -> Bool) throws -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            if test(try state()) { return true }
            usleep(40_000)
        }
        return test(try state())
    }

    /// The names of everything in the data folder, folders included.
    func dataFiles() -> [String] {
        let fm = FileManager.default
        guard let e = fm.enumerator(atPath: data.path) else { return [] }
        return (e.allObjects as? [String] ?? []).sorted()
    }
}

extension Dictionary where Key == String, Value == Any {
    func doubles(_ key: String) -> [Double] { (self[key] as? [Any] ?? []).compactMap { ($0 as? NSNumber)?.doubleValue } }
    func bool(_ key: String) -> Bool { self[key] as? Bool ?? false }
    func string(_ key: String) -> String { self[key] as? String ?? "" }
    func strings(_ key: String) -> [String] { self[key] as? [String] ?? [] }
    func dict(_ key: String) -> [String: Any] { self[key] as? [String: Any] ?? [:] }
    func number(_ key: String) -> Double { (self[key] as? NSNumber)?.doubleValue ?? .nan }
}

/// Whether a PNG has anything but one flat colour in it.
func pictureHasContent(_ png: Data) -> Bool {
    guard let source = CGImageSourceCreateWithData(png as CFData, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
          let bytes = image.dataProvider?.data as Data?, bytes.count > 1024 else { return false }
    var seen = Set<UInt32>()
    let step = max(4, (bytes.count / 4 / 4000) * 4)
    var i = 0
    while i + 3 < bytes.count {
        var pixel = UInt32(bytes[i]) << 24
        pixel |= UInt32(bytes[i + 1]) << 16
        pixel |= UInt32(bytes[i + 2]) << 8
        pixel |= UInt32(bytes[i + 3])
        seen.insert(pixel)
        if seen.count > 8 { return true }
        i += step
    }
    return false
}
