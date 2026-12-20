// config.toml on disk: read at the start, watched for edits (the user's or
// Settings'), and changed one key at a time so comments and order stay. A file
// with a mistake that spoils all of it changes nothing and is never written over.

import Foundation
import ConduCore

public final class ConfigStore {
    public private(set) var config = Config()
    public private(set) var problems: [ConfigProblem] = []
    public private(set) var text = ""
    /// The file can't be read as it is: the settings stay as they were and nothing is written.
    public private(set) var stuck = false
    public let gate: FileGate
    public var onChange: (() -> Void)?

    private var source: DispatchSourceFileSystemObject?
    private var pending: DispatchWorkItem?

    public var url: URL { gate.dataDir.appendingPathComponent("config.toml") }

    public init(gate: FileGate) {
        self.gate = gate
        try? gate.makeDirectory(gate.dataDir)
        if !FileManager.default.fileExists(atPath: url.path) { try? gate.write(ConfigStore.starter, to: url) }
        reload()
    }

    /// What a new config.toml says: nothing is set, and how to set something.
    static let starter = """
    # Condu's settings. Every line is optional: what is not here is the default.
    # Settings (in the menu bar icon's menu) writes this file for you, and edits
    # made here take effect at once.
    #
    # theme = "auto"          # auto, wallpaper, glass, mono, black, graphite, light, ocean, forest, sunset, rose, violet
    #
    # [island]
    # idle = "clock"          # clock, line, pill or hidden
    # expanded_w = 560

    """

    /// Reads the file again; true when there is something new to tell.
    @discardableResult
    func reload() -> Bool {
        let before = (config, text, problems)
        if let fresh = read() {
            let (parsed, found) = Config.parse(fresh)
            problems = found
            stuck = found.contains(where: \.wholeFile)
            if !stuck { (config, text) = (parsed, fresh) }
        } else {
            problems = [.unreadable]
            stuck = true
        }
        for p in problems { Log.debug("config: \(p)") }
        return before != (config, text, problems)
    }

    /// The file's text: empty when there is no file, nil when there is one that can't be read.
    private func read() -> String? {
        do {
            return try String(contentsOf: url, encoding: .utf8)
        } catch CocoaError.fileReadNoSuchFile {
            return ""
        } catch {
            return nil
        }
    }

    /// Sets one key (`value` is already TOML); true when it was written. It
    /// isn't when the config would reject the value, or while `stuck`.
    @discardableResult
    public func set(table: String, key: String, value: String) -> Bool {
        // First what an editor saved a moment ago: that isn't written over unread.
        let edited = reload()
        let written = !stuck && write(table, key, value)
        if (written && reload()) || edited { onChange?() }
        return written
    }

    private func write(_ table: String, _ key: String, _ value: String) -> Bool {
        let next = ConfigEdit.set(text, table: table, key: key, value: value)
        guard Config.parse(next).1.count <= problems.count else {
            Log.debug("config: \(table).\(key) not written: it would not be valid")
            return false
        }
        return (try? gate.write(next, to: url)) != nil
    }

    /// Tells `onChange` when the file is edited. The folder is watched, not
    /// the file: editors write a new file and move it over the old one.
    public func watch() {
        let fd = Darwin.open(gate.dataDir.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .rename], queue: .main)
        src.setEventHandler { [weak self] in
            guard let self = self else { return }
            // Editors write in several steps: wait until they are done.
            self.pending?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self = self else { return }
                if self.reload() { self.onChange?() }
            }
            self.pending = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
        }
        src.setCancelHandler { close(fd) }
        src.resume()
        source = src
    }

    public func stop() {
        source?.cancel()
        source = nil
    }
}
