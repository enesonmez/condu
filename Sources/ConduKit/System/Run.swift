// The one place in Condu that starts another program. Nothing else may
// (`scripts/check-forbidden.sh` looks for it), and what this file starts is a
// short list that is written down here, not something a caller can name:
//
//   - `/usr/sbin/screencapture`, macOS' own screenshot tool, for the Tools tab;
//   - LibreOffice's `soffice`, only if the user has installed LibreOffice in
//     /Applications, to convert spreadsheets and presentations;
//   - `/usr/bin/ditto`, macOS' own tool, to unpack an update the user asked
//     for, after its signature was checked (`Updater.swift`).
//
// A program is started by its full path, with its arguments as a list: there
// is no shell in between, so nothing in a file's name can become a command.
// It gets a small environment of its own, no input, a time limit, and it is
// ended when its limit is up or the user stops the work. Nothing is ever
// started with more rights than Condu has: no `sudo`, no helper, no
// administrator.
//
// Tests and the end-to-end tests' Condu get a `ScriptedRunner`, which starts
// nothing and only notes what was asked.

import ConduCore
import Foundation

/// The programs Condu may start. The list is this enum: a new program is a new case, in this file.
public enum RunTool: String, CaseIterable {
    case screencapture
    case soffice
    case ditto

    /// Where the program is: a fixed place, never looked up along a path.
    var path: String {
        switch self {
        case .screencapture: return "/usr/sbin/screencapture"
        case .soffice: return "/Applications/LibreOffice.app/Contents/MacOS/soffice"
        case .ditto: return "/usr/bin/ditto"
        }
    }
}

public struct RunResult: Equatable {
    public enum End: String, Equatable {
        /// It ended by itself; `status` is what it gave back.
        case exited
        /// It took longer than allowed and was ended.
        case timedOut
        /// The user stopped the work and it was ended.
        case stopped
    }

    public var end: End
    public var status: Int32
    /// What it printed, both kinds together, at most `MacRunner.mostOutput` bytes. For the log's eyes only.
    public var output: String

    public init(end: End = .exited, status: Int32 = 0, output: String = "") {
        self.end = end
        self.status = status
        self.output = output
    }

    public var worked: Bool { end == .exited && status == 0 }
}

public protocol Runner: AnyObject {
    /// Whether the program is on this Mac and may be started.
    func has(_ tool: RunTool) -> Bool
    /// Starts `tool` and waits until it has ended, at most `timeout` seconds.
    /// Nil when it couldn't be started at all. Never call it on the main
    /// thread: it waits. `folder` is where the program runs (one of Condu's
    /// own work folders).
    func run(_ tool: RunTool, _ arguments: [String], in folder: URL, timeout: TimeInterval, stop: StopFlag?) -> RunResult?
}

public final class MacRunner: Runner {
    /// More than this of what a program prints is thrown away.
    static let mostOutput = 64 * 1024
    /// After being asked to end, a program gets this long before it is ended for good.
    static let grace: TimeInterval = 2

    private let paths: [RunTool: String]

    public init() {
        paths = Dictionary(uniqueKeysWithValues: RunTool.allCases.map { ($0, $0.path) })
    }

    /// For the tests: harmless programs of the system stand in for the real ones.
    init(paths: [RunTool: String]) {
        self.paths = paths
    }

    public func has(_ tool: RunTool) -> Bool { MacRunner.runnable(paths[tool]) != nil }

    /// The program at `path`, if it is one that may be started: a real file
    /// at exactly this place (no link that leads elsewhere), that can be
    /// run, and that only its owner can change, who is the system or the user.
    static func runnable(_ path: String?) -> URL? {
        guard let path = path, path.hasPrefix("/") else { return nil }
        let url = URL(fileURLWithPath: path)
        guard url.resolvingSymlinksInPath().path == url.standardizedFileURL.path else { return nil }
        let fm = FileManager.default
        guard let info = try? fm.attributesOfItem(atPath: path), info[.type] as? FileAttributeType == .typeRegular,
              fm.isExecutableFile(atPath: path) else { return nil }
        let mode = (info[.posixPermissions] as? NSNumber)?.intValue ?? 0o777
        let owner = (info[.ownerAccountID] as? NSNumber)?.uint32Value ?? UInt32.max
        // Anybody could have put something else there if anybody can write to it.
        guard mode & 0o022 == 0, owner == 0 || owner == getuid() else { return nil }
        return url
    }

    /// What a started program knows of its surroundings: where to find the
    /// system's tools, whose home it is and where temporary files go.
    /// Nothing else of Condu's own environment is passed on.
    static func environment() -> [String: String] {
        ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": NSHomeDirectory(), "TMPDIR": NSTemporaryDirectory(),
         "USER": NSUserName(), "LOGNAME": NSUserName(), "LANG": "en_US.UTF-8"]
    }

    public func run(_ tool: RunTool, _ arguments: [String], in folder: URL, timeout: TimeInterval, stop: StopFlag?) -> RunResult? {
        // It waits: on the main thread the island would stand still.
        guard !Thread.isMainThread, let program = MacRunner.runnable(paths[tool]) else {
            Log.debug("run: \(tool.rawValue) can't be started here")
            return nil
        }
        let process = Process()
        process.executableURL = program
        process.arguments = arguments
        process.currentDirectoryURL = folder
        process.environment = MacRunner.environment()
        process.standardInput = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        // What it prints is taken as it comes, so a talkative program never waits for room.
        let lock = NSLock()
        var printed = Data()
        let allSaid = DispatchSemaphore(value: 0)
        pipe.fileHandleForReading.readabilityHandler = { handle in
            let chunk = handle.availableData
            guard !chunk.isEmpty else {
                handle.readabilityHandler = nil
                allSaid.signal()
                return
            }
            lock.lock()
            if printed.count < MacRunner.mostOutput { printed.append(chunk.prefix(MacRunner.mostOutput - printed.count)) }
            lock.unlock()
        }
        let ended = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in ended.signal() }
        do { try process.run() } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            Log.debug("run: \(tool.rawValue) didn't start")
            return nil
        }

        var end = RunResult.End.exited
        let deadline = Date().addingTimeInterval(timeout)
        while ended.wait(timeout: .now() + 0.1) == .timedOut {
            if stop?.isSet == true { end = .stopped } else if Date() >= deadline { end = .timedOut } else { continue }
            // Asked first; if it doesn't listen, ended.
            process.terminate()
            if ended.wait(timeout: .now() + MacRunner.grace) == .timedOut {
                kill(process.processIdentifier, SIGKILL)
                ended.wait()
            }
            break
        }
        // What it said last may still be on its way. (Not for long: a program it started itself may hold the pipe open.)
        _ = allSaid.wait(timeout: .now() + 1)
        pipe.fileHandleForReading.readabilityHandler = nil
        lock.lock()
        let output = String(decoding: printed, as: UTF8.self)
        lock.unlock()
        // (The arguments hold file names, which are the user's: they are not logged.)
        Log.debug("run: \(tool.rawValue) \(end.rawValue) \(process.terminationStatus)")
        return RunResult(end: end, status: process.terminationStatus, output: output)
    }
}

/// A runner that starts nothing, for tests: it notes what was asked and answers as it was told.
public final class ScriptedRunner: Runner {
    /// The programs that "are there".
    public var tools: Set<RunTool> = [.screencapture]
    /// What was asked, in order: the program's name and its arguments.
    public private(set) var ran: [(tool: RunTool, arguments: [String], folder: URL)] = []
    /// The programs that are started for real all the same: macOS' unpacker, on an archive a test made itself.
    public var real: Set<RunTool> = []
    /// What a program "does" and gives back; without one, every run works and prints nothing.
    public var answer: ((RunTool, [String], URL, StopFlag?) -> RunResult?)?
    private let lock = NSLock()

    public init() {}

    public func has(_ tool: RunTool) -> Bool { tools.contains(tool) }

    public func run(_ tool: RunTool, _ arguments: [String], in folder: URL, timeout: TimeInterval, stop: StopFlag?) -> RunResult? {
        guard tools.contains(tool) else { return nil }
        lock.lock()
        ran.append((tool, arguments, folder))
        let (answer, real) = (self.answer, self.real)
        lock.unlock()
        if real.contains(tool) { return MacRunner().run(tool, arguments, in: folder, timeout: timeout, stop: stop) }
        if let answer = answer { return answer(tool, arguments, folder, stop) }
        return stop?.isSet == true ? RunResult(end: .stopped, status: 15) : RunResult()
    }
}

public extension Services {
    var runner: Runner { self.get("runner") { MacRunner() as Runner } }
}
