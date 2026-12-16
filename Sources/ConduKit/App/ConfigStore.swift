// config.toml on disk: read at the start, watched for edits (the user's or
// Settings'), and changed one key at a time so comments and order stay.

import Foundation
import ConduCore

public final class ConfigStore {
    public private(set) var config = Config()
    public private(set) var problems: [ConfigProblem] = []
    public private(set) var text = ""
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

    @discardableResult
    func reload() -> Bool {
        let fresh = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        let (parsed, found) = Config.parse(fresh)
        let changed = parsed != config || fresh != text
        text = fresh
        config = parsed
        problems = found
        for p in found { Log.debug("config: \(p)") }
        return changed
    }

    /// Sets one key (`value` is already TOML). A change the config would
    /// reject is not written; true when it was.
    @discardableResult
    public func set(table: String, key: String, value: String) -> Bool {
        set(table: table, [(key, value)])
    }

    @discardableResult
    public func set(table: String, _ pairs: [(String, String)]) -> Bool {
        var next = text
        for (key, value) in pairs { next = ConfigEdit.set(next, table: table, key: key, value: value) }
        let (_, found) = Config.parse(next)
        guard found.count <= problems.count else {
            Log.debug("config: \(table).\(pairs.map(\.0).joined(separator: ",")) not written: it would not be valid")
            return false
        }
        do { try gate.write(next, to: url) } catch { return false }
        if reload() { onChange?() }
        return true
    }

    public func remove(table: String, key: String) {
        let next = ConfigEdit.remove(text, table: table, key: key)
        guard next != text, (try? gate.write(next, to: url)) != nil else { return }
        if reload() { onChange?() }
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
